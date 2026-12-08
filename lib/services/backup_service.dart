import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/app_settings.dart';
import '../models/assignment.dart';
import '../models/subject_tag.dart';

enum RestoreMode {
  merge,
  replace,
}

class BackupData {
  static const int currentSchemaVersion = 1;
  static const String appIdentifier = 'AssignmentTracker';

  final int version;
  final DateTime exportedAt;
  final List<SubjectTag> tags;
  final List<Assignment> assignments;
  final Map<int, String> exportedTagNamesById;
  final AppSettings? settings;

  const BackupData({
    this.version = currentSchemaVersion,
    required this.exportedAt,
    required this.tags,
    required this.assignments,
    this.exportedTagNamesById = const {},
    this.settings,
  });

  int get totalSubtasks =>
      assignments.fold<int>(0, (sum, a) => sum + a.subtasks.length);

  Map<String, dynamic> toJson() {
    final tagById = {
      for (final tag in tags)
        if (tag.id != null) tag.id!: tag,
    };

    return {
      'app': appIdentifier,
      'version': version,
      'exportedAt': exportedAt.toUtc().toIso8601String(),
      'subjectTags': tags
          .map(
            (t) => {
              'id': t.id,
              'name': t.name,
              'colorValue': t.colorValue,
            },
          )
          .toList(),
      'assignments': assignments.map((a) {
        final tag = a.subjectId != null ? tagById[a.subjectId!] : null;
        return {
          'title': a.title,
          'description': a.description,
          'deadlineMillis': a.deadline.millisecondsSinceEpoch,
          'subjectId': a.subjectId,
          'subjectName': tag?.name,
          'isCompleted': a.isCompleted,
          'createdAtMillis': a.createdAt.millisecondsSinceEpoch,
          'priority': a.priority.dbValue,
          'subtasks': a.subtasks.map((s) => s.toJson()).toList(),
        };
      }).toList(),
      if (settings != null) 'settings': settings!.toKeyValues(),
    };
  }

  String toPrettyJsonString() {
    return const JsonEncoder.withIndent('  ').convert(toJson());
  }

  factory BackupData.fromJsonString(String raw) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      throw const FormatException('The selected file is not valid JSON.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid backup format: expected a JSON object.',
      );
    }

    final app = decoded['app'];
    if (app != null && app != appIdentifier) {
      throw const FormatException(
        'This JSON file was not created by Assignment Tracker.',
      );
    }

    final rawAssignments = decoded['assignments'];
    final rawTags = decoded['subjectTags'];
    if (rawAssignments is! List && rawTags is! List) {
      throw const FormatException(
        'Backup file is missing assignments and subjectTags data.',
      );
    }

    final version = (decoded['version'] as num?)?.toInt() ?? 1;
    final exportedAtStr = decoded['exportedAt'] as String?;
    final exportedAt = exportedAtStr != null
        ? (DateTime.tryParse(exportedAtStr)?.toLocal() ?? DateTime.now())
        : DateTime.now();

    final parsedTags = <SubjectTag>[];
    final tagNamesById = <int, String>{};
    if (rawTags is List) {
      for (final item in rawTags) {
        if (item is! Map) continue;
        final name = (item['name'] as String?)?.trim() ?? '';
        if (name.isEmpty) continue;
        final id = (item['id'] as num?)?.toInt();
        final colorValue =
            (item['colorValue'] as num?)?.toInt() ?? kTagColorPalette.first;
        parsedTags.add(SubjectTag(id: id, name: name, colorValue: colorValue));
        if (id != null) {
          tagNamesById[id] = name;
        }
      }
    }

    final parsedAssignments = <Assignment>[];
    if (rawAssignments is List) {
      for (final item in rawAssignments) {
        if (item is! Map) continue;
        final title = (item['title'] as String?)?.trim() ?? '';
        if (title.isEmpty) continue;

        final deadlineMillis = (item['deadlineMillis'] as num?)?.toInt();
        if (deadlineMillis == null) continue;

        final createdAtMillis =
            (item['createdAtMillis'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch;
        final description = (item['description'] as String?) ?? '';
        final isCompleted = (item['isCompleted'] as bool?) ?? false;
        final priority = AssignmentPriority.fromDbValue(
          (item['priority'] as num?)?.toInt(),
        );

        int? subjectId = (item['subjectId'] as num?)?.toInt();
        final subjectName = (item['subjectName'] as String?)?.trim();
        if (subjectName != null && subjectName.isNotEmpty) {
          if (subjectId != null) {
            tagNamesById.putIfAbsent(subjectId, () => subjectName);
          } else {
            // Look up or synthesize an ID reference by matching tag name
            for (final t in parsedTags) {
              if (t.name.toLowerCase() == subjectName.toLowerCase() &&
                  t.id != null) {
                subjectId = t.id;
                break;
              }
            }
          }
        }

        final subtasks = <SubtaskItem>[];
        final rawSubtasks = item['subtasks'];
        if (rawSubtasks is List) {
          for (final sub in rawSubtasks) {
            if (sub is! Map) continue;
            final subTitle = (sub['title'] as String?)?.trim() ?? '';
            if (subTitle.isEmpty) continue;
            subtasks.add(
              SubtaskItem(
                title: subTitle,
                isDone: (sub['isDone'] as bool?) ?? false,
              ),
            );
          }
        }

        parsedAssignments.add(
          Assignment(
            title: title,
            description: description,
            deadline: DateTime.fromMillisecondsSinceEpoch(deadlineMillis),
            subjectId: subjectId,
            isCompleted: isCompleted,
            createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMillis),
            priority: priority,
            subtasks: subtasks,
          ),
        );
      }
    }

    AppSettings? parsedSettings;
    final rawSettings = decoded['settings'];
    if (rawSettings is Map) {
      final kv = <String, String>{};
      rawSettings.forEach((k, v) {
        if (k is String && v != null) {
          kv[k] = v.toString();
        }
      });
      if (kv.isNotEmpty) {
        parsedSettings = AppSettings.fromKeyValues(kv);
      }
    }

    return BackupData(
      version: version,
      exportedAt: exportedAt,
      tags: parsedTags,
      assignments: parsedAssignments,
      exportedTagNamesById: tagNamesById,
      settings: parsedSettings,
    );
  }
}

class RestoreSummary {
  final int tagsAdded;
  final int assignmentsImported;
  final int duplicatesSkipped;
  final bool settingsRestored;

  const RestoreSummary({
    required this.tagsAdded,
    required this.assignmentsImported,
    this.duplicatesSkipped = 0,
    this.settingsRestored = false,
  });
}

enum BackupFileStatus {
  success,
  cancelled,
  error,
}

class BackupSaveResult {
  final BackupFileStatus status;
  final String? fileName;
  final String? errorMessage;

  const BackupSaveResult({
    required this.status,
    this.fileName,
    this.errorMessage,
  });
}

class BackupPickResult {
  final BackupFileStatus status;
  final String? content;
  final String? fileName;
  final String? errorMessage;

  const BackupPickResult({
    required this.status,
    this.content,
    this.fileName,
    this.errorMessage,
  });
}

class BackupService {
  BackupService._();

  static final BackupService instance = BackupService._();
  static const MethodChannel _channel = MethodChannel(
    'com.assignmenttracker/backup',
  );

  String defaultBackupFileName([DateTime? now]) {
    final stamp = DateFormat('yyyy-MM-dd_HHmm').format(now ?? DateTime.now());
    return 'assignment_tracker_backup_$stamp.json';
  }

  Future<BackupSaveResult> exportToFile({
    required List<SubjectTag> tags,
    required List<Assignment> assignments,
    AppSettings? settings,
  }) async {
    final backup = BackupData(
      exportedAt: DateTime.now(),
      tags: tags,
      assignments: assignments,
      settings: settings,
    );
    final fileName = defaultBackupFileName(backup.exportedAt);
    final jsonContent = backup.toPrettyJsonString();

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'saveBackupFile',
        {
          'fileName': fileName,
          'content': jsonContent,
        },
      );
      final status = result?['status'] as String?;
      if (status == 'saved') {
        return BackupSaveResult(
          status: BackupFileStatus.success,
          fileName: (result?['fileName'] as String?) ?? fileName,
        );
      }
      if (status == 'cancelled') {
        return const BackupSaveResult(status: BackupFileStatus.cancelled);
      }
      return BackupSaveResult(
        status: BackupFileStatus.error,
        errorMessage:
            (result?['message'] as String?) ?? 'Could not save backup file.',
      );
    } on PlatformException catch (e) {
      return BackupSaveResult(
        status: BackupFileStatus.error,
        errorMessage: e.message ?? 'Could not save backup file.',
      );
    } on MissingPluginException {
      return const BackupSaveResult(
        status: BackupFileStatus.error,
        errorMessage: 'Backup export is only supported on Android.',
      );
    }
  }

  Future<BackupPickResult> pickBackupFile() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'pickBackupFile',
      );
      final status = result?['status'] as String?;
      if (status == 'loaded') {
        return BackupPickResult(
          status: BackupFileStatus.success,
          content: result?['content'] as String?,
          fileName: result?['fileName'] as String?,
        );
      }
      if (status == 'cancelled') {
        return const BackupPickResult(status: BackupFileStatus.cancelled);
      }
      return BackupPickResult(
        status: BackupFileStatus.error,
        errorMessage:
            (result?['message'] as String?) ?? 'Could not read backup file.',
      );
    } on PlatformException catch (e) {
      return BackupPickResult(
        status: BackupFileStatus.error,
        errorMessage: e.message ?? 'Could not read backup file.',
      );
    } on MissingPluginException {
      return const BackupPickResult(
        status: BackupFileStatus.error,
        errorMessage: 'Backup import is only supported on Android.',
      );
    }
  }
}
