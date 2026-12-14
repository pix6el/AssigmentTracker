import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../data/database_helper.dart';
import '../models/app_settings.dart';
import '../models/assignment.dart';
import '../models/subject_tag.dart';

class CloudAuthResult {
  final bool success;
  final bool needsEmailConfirmation;
  final String? message;

  const CloudAuthResult({
    required this.success,
    this.needsEmailConfirmation = false,
    this.message,
  });
}

class CloudSyncResult {
  final bool success;
  final int syncedTags;
  final int syncedAssignments;
  final bool settingsUpdated;
  final String? message;

  const CloudSyncResult({
    required this.success,
    this.syncedTags = 0,
    this.syncedAssignments = 0,
    this.settingsUpdated = false,
    this.message,
  });
}

class CloudSyncService {
  CloudSyncService._();

  static final CloudSyncService instance = CloudSyncService._();
  static const String _knownTagIdsKey = 'cloud_known_tag_ids';
  static const String _knownAssignmentIdsKey = 'cloud_known_assignment_ids';

  final DatabaseHelper _db = DatabaseHelper.instance;

  bool _initialized = false;
  bool _isSyncing = false;
  DateTime? _lastLocalSyncFinishedAt;
  RealtimeChannel? _realtimeChannel;
  Timer? _realtimeDebounce;

  bool get isInitialized => _initialized;
  bool get isSyncing => _isSyncing;

  SupabaseClient? get _client =>
      _initialized ? Supabase.instance.client : null;

  User? get currentUser => _client?.auth.currentUser;
  bool get isSignedIn => currentUser != null;
  String? get currentUserEmail => currentUser?.email;

  Stream<AuthState>? get authStateChanges => _client?.auth.onAuthStateChange;

  Future<void> initialize() async {
    if (_initialized || !SupabaseConfig.isConfigured) return;
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.publishableKey,
      );
      _initialized = true;
    } catch (_) {
      _initialized = false;
    }
  }

  Future<CloudAuthResult> signIn({
    required String email,
    required String password,
  }) async {
    if (!_initialized) {
      await initialize();
    }
    final client = _client;
    if (client == null) {
      return const CloudAuthResult(
        success: false,
        message: 'Cloud service is unavailable right now.',
      );
    }

    try {
      await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      return const CloudAuthResult(success: true);
    } on AuthException catch (e) {
      return CloudAuthResult(success: false, message: e.message);
    } catch (e) {
      return CloudAuthResult(
        success: false,
        message: 'Could not sign in: $e',
      );
    }
  }

  Future<CloudAuthResult> signUp({
    required String email,
    required String password,
  }) async {
    if (!_initialized) {
      await initialize();
    }
    final client = _client;
    if (client == null) {
      return const CloudAuthResult(
        success: false,
        message: 'Cloud service is unavailable right now.',
      );
    }

    try {
      final response = await client.auth.signUp(
        email: email.trim(),
        password: password,
      );
      final needsConfirmation =
          response.session == null && response.user != null;
      return CloudAuthResult(
        success: true,
        needsEmailConfirmation: needsConfirmation,
        message: needsConfirmation
            ? 'Account created! Check your email to confirm, then sign in.'
            : null,
      );
    } on AuthException catch (e) {
      return CloudAuthResult(success: false, message: e.message);
    } catch (e) {
      return CloudAuthResult(
        success: false,
        message: 'Could not create account: $e',
      );
    }
  }

  Future<void> signOut() async {
    stopRealtime();
    final client = _client;
    if (client != null) {
      try {
        await client.auth.signOut();
      } catch (_) {}
    }
    await _db.saveKnownCloudIds(_knownTagIdsKey, <String>{});
    await _db.saveKnownCloudIds(_knownAssignmentIdsKey, <String>{});
    final settings = await _db.getAppSettings();
    await _db.saveAppSettings(settings.copyWith(clearCloudLastSync: true));
  }

  void startRealtime({required VoidCallback onRemoteChange}) {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return;

    stopRealtime();
    final channel = client.channel('public:sync_changes_${user.id}');
    void handleChange(PostgresChangePayload payload) {
      if (_isSyncing) return;
      final finished = _lastLocalSyncFinishedAt;
      if (finished != null &&
          DateTime.now().difference(finished).inMilliseconds < 1500) {
        return;
      }
      _realtimeDebounce?.cancel();
      _realtimeDebounce = Timer(const Duration(milliseconds: 800), () {
        onRemoteChange();
      });
    }

    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'assignments',
          callback: handleChange,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'subject_tags',
          callback: handleChange,
        )
        .subscribe();

    _realtimeChannel = channel;
  }

  void stopRealtime() {
    _realtimeDebounce?.cancel();
    _realtimeDebounce = null;
    final channel = _realtimeChannel;
    _realtimeChannel = null;
    if (channel != null) {
      try {
        _client?.removeChannel(channel);
      } catch (_) {}
    }
  }

  int _parseUpdatedAtMillis(dynamic raw) {
    if (raw is String) {
      return DateTime.tryParse(raw)?.millisecondsSinceEpoch ?? 0;
    }
    if (raw is num) return raw.toInt();
    return 0;
  }

  List<SubtaskItem> _parseRemoteSubtasks(dynamic raw) {
    if (raw is! List) return const [];
    final items = <SubtaskItem>[];
    for (final item in raw) {
      if (item is Map) {
        final sub = SubtaskItem.fromJson(Map<String, dynamic>.from(item));
        if (sub.title.trim().isNotEmpty) {
          items.add(sub);
        }
      }
    }
    return items;
  }

  Future<CloudSyncResult> syncNow() async {
    if (_isSyncing) {
      return const CloudSyncResult(
        success: false,
        message: 'Sync already in progress.',
      );
    }

    final client = _client;
    final user = currentUser;
    if (client == null || user == null) {
      return const CloudSyncResult(
        success: false,
        message: 'Sign in to sync with cloud.',
      );
    }

    _isSyncing = true;
    try {
      await _db.ensureSyncIds();

      // Step A: Push pending local deletions (assignments first, then tags)
      final pendingDeletions = await _db.getPendingDeletions();
      if (pendingDeletions.isNotEmpty) {
        final assignmentDeletionIds = pendingDeletions
            .where((d) => d.entityType == 'assignment')
            .map((d) => d.syncId)
            .toList();
        if (assignmentDeletionIds.isNotEmpty) {
          await client
              .from('assignments')
              .delete()
              .inFilter('id', assignmentDeletionIds);
        }

        final tagDeletionIds = pendingDeletions
            .where((d) => d.entityType == 'subject_tag')
            .map((d) => d.syncId)
            .toList();
        if (tagDeletionIds.isNotEmpty) {
          await client
              .from('subject_tags')
              .delete()
              .inFilter('id', tagDeletionIds);
        }

        await _db.clearPendingDeletions(pendingDeletions);
      }

      // Step B: Pull remote rows
      final remoteTagRows = List<Map<String, dynamic>>.from(
        await client.from('subject_tags').select(),
      );
      final remoteAssignmentRows = List<Map<String, dynamic>>.from(
        await client.from('assignments').select(),
      );

      // Step C: Merge Subject Tags
      final knownTagIds = await _db.getKnownCloudIds(_knownTagIdsKey);
      final localTags = await _db.getSubjectTags();
      final remoteTagById = <String, Map<String, dynamic>>{};
      final remoteTagByLowerName = <String, Map<String, dynamic>>{};
      for (final row in remoteTagRows) {
        final id = row['id'] as String?;
        final name = (row['name'] as String?)?.trim().toLowerCase();
        if (id != null && id.isNotEmpty) {
          remoteTagById[id] = row;
        }
        if (name != null && name.isNotEmpty) {
          remoteTagByLowerName[name] = row;
        }
      }

      final matchedRemoteTagIds = <String>{};
      final finalSyncedTagIds = <String>{};

      for (final localTag in localTags) {
        final syncId = localTag.syncId;
        if (syncId == null || syncId.isEmpty) continue;

        final remoteById = remoteTagById[syncId];
        final remoteByName =
            remoteTagByLowerName[localTag.name.trim().toLowerCase()];

        if (remoteById != null) {
          matchedRemoteTagIds.add(syncId);
          finalSyncedTagIds.add(syncId);
          final remoteUpdated = _parseUpdatedAtMillis(remoteById['updated_at']);
          if (localTag.updatedAtMillis > remoteUpdated) {
            final upserted = await client
                .from('subject_tags')
                .upsert({
                  'id': syncId,
                  'user_id': user.id,
                  'name': localTag.name,
                  'color_value': localTag.colorValue,
                })
                .select()
                .maybeSingle();
            if (upserted != null) {
              await _db.updateSubjectTag(
                localTag.copyWith(
                  updatedAtMillis: _parseUpdatedAtMillis(upserted['updated_at']),
                ),
                preserveTimestamp: true,
              );
            }
          } else if (remoteUpdated > localTag.updatedAtMillis) {
            await _db.updateSubjectTag(
              localTag.copyWith(
                name: (remoteById['name'] as String?) ?? localTag.name,
                colorValue:
                    (remoteById['color_value'] as num?)?.toInt() ??
                    localTag.colorValue,
                updatedAtMillis: remoteUpdated,
              ),
              preserveTimestamp: true,
            );
          }
        } else if (remoteByName != null) {
          final remoteId = remoteByName['id'] as String;
          matchedRemoteTagIds.add(remoteId);
          finalSyncedTagIds.add(remoteId);
          final remoteUpdated =
              _parseUpdatedAtMillis(remoteByName['updated_at']);

          if (localTag.updatedAtMillis > remoteUpdated) {
            final upserted = await client
                .from('subject_tags')
                .upsert({
                  'id': remoteId,
                  'user_id': user.id,
                  'name': localTag.name,
                  'color_value': localTag.colorValue,
                })
                .select()
                .maybeSingle();
            await _db.updateSubjectTag(
              localTag.copyWith(
                syncId: remoteId,
                updatedAtMillis: upserted != null
                    ? _parseUpdatedAtMillis(upserted['updated_at'])
                    : localTag.updatedAtMillis,
              ),
              preserveTimestamp: true,
            );
          } else {
            await _db.updateSubjectTag(
              localTag.copyWith(
                syncId: remoteId,
                name: (remoteByName['name'] as String?) ?? localTag.name,
                colorValue:
                    (remoteByName['color_value'] as num?)?.toInt() ??
                    localTag.colorValue,
                updatedAtMillis: remoteUpdated,
              ),
              preserveTimestamp: true,
            );
          }
        } else if (knownTagIds.contains(syncId)) {
          if (localTag.id != null) {
            await _db.deleteSubjectTag(localTag.id!, recordDeletion: false);
          }
        } else {
          final upserted = await client
              .from('subject_tags')
              .upsert({
                'id': syncId,
                'user_id': user.id,
                'name': localTag.name,
                'color_value': localTag.colorValue,
              })
              .select()
              .maybeSingle();
          if (upserted != null) {
            await _db.updateSubjectTag(
              localTag.copyWith(
                updatedAtMillis: _parseUpdatedAtMillis(upserted['updated_at']),
              ),
              preserveTimestamp: true,
            );
          }
          finalSyncedTagIds.add(syncId);
        }
      }

      for (final row in remoteTagRows) {
        final remoteId = row['id'] as String?;
        if (remoteId == null || matchedRemoteTagIds.contains(remoteId)) {
          continue;
        }
        final name = (row['name'] as String?)?.trim() ?? '';
        if (name.isEmpty) continue;
        final colorValue =
            (row['color_value'] as num?)?.toInt() ?? kTagColorPalette.first;
        final remoteUpdated = _parseUpdatedAtMillis(row['updated_at']);
        await _db.insertSubjectTag(
          SubjectTag(
            name: name,
            colorValue: colorValue,
            syncId: remoteId,
            updatedAtMillis: remoteUpdated,
          ),
        );
        finalSyncedTagIds.add(remoteId);
      }

      // Step D: Merge Assignments
      final mergedTags = await _db.getSubjectTags();
      final localTagIdToSyncId = <int, String>{};
      final syncIdToLocalTagId = <String, int>{};
      for (final tag in mergedTags) {
        if (tag.id != null && tag.syncId != null && tag.syncId!.isNotEmpty) {
          localTagIdToSyncId[tag.id!] = tag.syncId!;
          syncIdToLocalTagId[tag.syncId!] = tag.id!;
        }
      }

      final knownAssignmentIds =
          await _db.getKnownCloudIds(_knownAssignmentIdsKey);
      final localAssignments = await _db.getAssignments();
      final remoteAssignmentById = <String, Map<String, dynamic>>{};
      final remoteAssignmentByKey = <String, Map<String, dynamic>>{};

      for (final row in remoteAssignmentRows) {
        final id = row['id'] as String?;
        final title = (row['title'] as String?)?.trim().toLowerCase() ?? '';
        final deadlineMillis = (row['deadline_millis'] as num?)?.toInt() ?? 0;
        if (id != null && id.isNotEmpty) {
          remoteAssignmentById[id] = row;
        }
        if (title.isNotEmpty) {
          remoteAssignmentByKey['$title|$deadlineMillis'] = row;
        }
      }

      Map<String, dynamic> toRemotePayload(
        Assignment a,
        String overrideId,
      ) {
        return {
          'id': overrideId,
          'user_id': user.id,
          'title': a.title,
          'description': a.description,
          'deadline_millis': a.deadline.millisecondsSinceEpoch,
          'subject_tag_id':
              a.subjectId != null ? localTagIdToSyncId[a.subjectId!] : null,
          'is_completed': a.isCompleted,
          'calendar_event_id': a.calendarEventId,
          'created_at_millis': a.createdAt.millisecondsSinceEpoch,
          'priority': a.priority.dbValue,
          'subtasks': a.subtasks.map((s) => s.toJson()).toList(),
        };
      }

      Assignment fromRemoteRow(
        Map<String, dynamic> row, {
        int? localId,
      }) {
        final remoteTagSyncId = row['subject_tag_id'] as String?;
        final resolvedSubjectId =
            remoteTagSyncId != null ? syncIdToLocalTagId[remoteTagSyncId] : null;
        final deadlineMillis = (row['deadline_millis'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch;
        final createdAtMillis = (row['created_at_millis'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch;
        return Assignment(
          id: localId,
          title: (row['title'] as String?) ?? '',
          description: (row['description'] as String?) ?? '',
          deadline: DateTime.fromMillisecondsSinceEpoch(deadlineMillis),
          subjectId: resolvedSubjectId,
          isCompleted: (row['is_completed'] as bool?) ?? false,
          calendarEventId: row['calendar_event_id'] as String?,
          createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMillis),
          priority: AssignmentPriority.fromDbValue(
            (row['priority'] as num?)?.toInt(),
          ),
          subtasks: _parseRemoteSubtasks(row['subtasks']),
          syncId: row['id'] as String?,
          updatedAtMillis: _parseUpdatedAtMillis(row['updated_at']),
        );
      }

      final matchedRemoteAssignmentIds = <String>{};
      final finalSyncedAssignmentIds = <String>{};

      for (final local in localAssignments) {
        final syncId = local.syncId;
        if (syncId == null || syncId.isEmpty) continue;

        final remoteById = remoteAssignmentById[syncId];
        final titleKey =
            '${local.title.trim().toLowerCase()}|${local.deadline.millisecondsSinceEpoch}';
        final remoteByKey = remoteAssignmentByKey[titleKey];

        if (remoteById != null) {
          matchedRemoteAssignmentIds.add(syncId);
          finalSyncedAssignmentIds.add(syncId);
          final remoteUpdated = _parseUpdatedAtMillis(remoteById['updated_at']);
          if (local.updatedAtMillis > remoteUpdated) {
            final upserted = await client
                .from('assignments')
                .upsert(toRemotePayload(local, syncId))
                .select()
                .maybeSingle();
            if (upserted != null) {
              await _db.updateAssignment(
                local.copyWith(
                  updatedAtMillis:
                      _parseUpdatedAtMillis(upserted['updated_at']),
                ),
                preserveTimestamp: true,
              );
            }
          } else if (remoteUpdated > local.updatedAtMillis) {
            await _db.updateAssignment(
              fromRemoteRow(remoteById, localId: local.id),
              preserveTimestamp: true,
            );
          }
        } else if (remoteByKey != null) {
          final remoteId = remoteByKey['id'] as String;
          matchedRemoteAssignmentIds.add(remoteId);
          finalSyncedAssignmentIds.add(remoteId);
          final remoteUpdated =
              _parseUpdatedAtMillis(remoteByKey['updated_at']);
          if (local.updatedAtMillis > remoteUpdated) {
            final upserted = await client
                .from('assignments')
                .upsert(toRemotePayload(local, remoteId))
                .select()
                .maybeSingle();
            await _db.updateAssignment(
              local.copyWith(
                syncId: remoteId,
                updatedAtMillis: upserted != null
                    ? _parseUpdatedAtMillis(upserted['updated_at'])
                    : local.updatedAtMillis,
              ),
              preserveTimestamp: true,
            );
          } else {
            await _db.updateAssignment(
              fromRemoteRow(remoteByKey, localId: local.id),
              preserveTimestamp: true,
            );
          }
        } else if (knownAssignmentIds.contains(syncId)) {
          if (local.id != null) {
            await _db.deleteAssignment(local.id!, recordDeletion: false);
          }
        } else {
          final upserted = await client
              .from('assignments')
              .upsert(toRemotePayload(local, syncId))
              .select()
              .maybeSingle();
          if (upserted != null) {
            await _db.updateAssignment(
              local.copyWith(
                updatedAtMillis:
                    _parseUpdatedAtMillis(upserted['updated_at']),
              ),
              preserveTimestamp: true,
            );
          }
          finalSyncedAssignmentIds.add(syncId);
        }
      }

      for (final row in remoteAssignmentRows) {
        final remoteId = row['id'] as String?;
        if (remoteId == null ||
            matchedRemoteAssignmentIds.contains(remoteId)) {
          continue;
        }
        final title = (row['title'] as String?)?.trim() ?? '';
        if (title.isEmpty) continue;
        await _db.insertAssignment(fromRemoteRow(row));
        finalSyncedAssignmentIds.add(remoteId);
      }

      // Step E: Sync Appearance Settings
      var settingsUpdated = false;
      var currentSettings = await _db.getAppSettings();
      final remoteSettingsRow = await client
          .from('user_settings')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      if (remoteSettingsRow != null &&
          remoteSettingsRow['settings'] is Map<String, dynamic>) {
        final remoteMap =
            Map<String, dynamic>.from(remoteSettingsRow['settings'] as Map);
        final remoteUpdated =
            _parseUpdatedAtMillis(remoteSettingsRow['updated_at']);
        final lastCloudSync = currentSettings.cloudLastSyncMillis ?? 0;

        if (lastCloudSync == 0 || remoteUpdated > lastCloudSync) {
          final themeModeStr = remoteMap['theme_mode'] as String?;
          final colorThemeStr = remoteMap['color_theme'] as String?;
          final nextThemeMode = switch (themeModeStr) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            'system' => ThemeMode.system,
            _ => currentSettings.themeMode,
          };
          final nextColorTheme = colorThemeStr != null
              ? AppColorTheme.fromName(colorThemeStr)
              : currentSettings.colorTheme;
          if (nextThemeMode != currentSettings.themeMode ||
              nextColorTheme != currentSettings.colorTheme) {
            currentSettings = currentSettings.copyWith(
              themeMode: nextThemeMode,
              colorTheme: nextColorTheme,
            );
            settingsUpdated = true;
          }
        }
      } else {
        await client.from('user_settings').upsert({
          'user_id': user.id,
          'settings': {
            'theme_mode': currentSettings.themeMode.name,
            'color_theme': currentSettings.colorTheme.name,
          },
        });
      }

      // Step F: Save sync checkpoints
      await _db.saveKnownCloudIds(_knownTagIdsKey, finalSyncedTagIds);
      await _db.saveKnownCloudIds(
        _knownAssignmentIdsKey,
        finalSyncedAssignmentIds,
      );
      await _db.saveAppSettings(
        currentSettings.copyWith(
          cloudLastSyncMillis: DateTime.now().millisecondsSinceEpoch,
        ),
      );

      _lastLocalSyncFinishedAt = DateTime.now();
      return CloudSyncResult(
        success: true,
        syncedTags: finalSyncedTagIds.length,
        syncedAssignments: finalSyncedAssignmentIds.length,
        settingsUpdated: settingsUpdated,
      );
    } on PostgrestException catch (e) {
      return CloudSyncResult(success: false, message: e.message);
    } catch (e) {
      return CloudSyncResult(
        success: false,
        message: 'Sync failed: $e',
      );
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> pushAppearanceSettings(AppSettings settings) async {
    final client = _client;
    final user = currentUser;
    if (client == null || user == null) return;
    try {
      await client.from('user_settings').upsert({
        'user_id': user.id,
        'settings': {
          'theme_mode': settings.themeMode.name,
          'color_theme': settings.colorTheme.name,
        },
      });
    } catch (_) {}
  }
}
