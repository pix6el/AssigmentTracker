import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/app_settings.dart';
import '../models/assignment.dart';
import '../models/subject_tag.dart';
import '../services/backup_service.dart';
import '../services/classroom_calendar_service.dart';
import '../utils/sync_uuid.dart';

class SyncDeletionRecord {
  final String entityType; // 'subject_tag' | 'assignment'
  final String syncId;
  final int deletedAtMillis;

  const SyncDeletionRecord({
    required this.entityType,
    required this.syncId,
    required this.deletedAtMillis,
  });

  Map<String, dynamic> toJson() => {
        'entityType': entityType,
        'syncId': syncId,
        'deletedAtMillis': deletedAtMillis,
      };

  factory SyncDeletionRecord.fromJson(Map<String, dynamic> json) {
    return SyncDeletionRecord(
      entityType: (json['entityType'] as String?) ?? '',
      syncId: (json['syncId'] as String?) ?? '',
      deletedAtMillis: (json['deletedAtMillis'] as num?)?.toInt() ?? 0,
    );
  }
}

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();
  static Database? _database;

  static const String _webTagsKey = 'web_subject_tags_v1';
  static const String _webAssignmentsKey = 'web_assignments_v1';
  static const String _webSettingsKey = 'web_app_settings_v1';
  static const String _webDeletionsKey = 'web_sync_deletions_v1';
  static const String _webNextIdKey = 'web_next_id_v1';

  static const List<SubjectTag> _starterTags = [
    SubjectTag(name: 'Mathematics', colorValue: 0xFF3F51B5),
    SubjectTag(name: 'Science', colorValue: 0xFF00897B),
    SubjectTag(name: 'English', colorValue: 0xFFFB8C00),
    SubjectTag(name: 'Computer Science', colorValue: 0xFF8E24AA),
    SubjectTag(name: 'Exam', colorValue: 0xFFE53935),
    SubjectTag(name: 'Test', colorValue: 0xFFD81B60),
  ];

  Future<Database> get database async {
    if (kIsWeb) {
      throw UnsupportedError('SQLite is not used on Web.');
    }
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'assignment_tracker.db');

    return openDatabase(
      fullPath,
      version: 5,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE subject_tags (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL UNIQUE COLLATE NOCASE,
            color_value INTEGER NOT NULL,
            sync_id TEXT,
            updated_at_millis INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE assignments (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            description TEXT,
            deadline_millis INTEGER NOT NULL,
            subject_id INTEGER,
            is_completed INTEGER NOT NULL DEFAULT 0,
            calendar_event_id TEXT,
            created_at_millis INTEGER NOT NULL,
            priority INTEGER NOT NULL DEFAULT 1,
            subtasks_json TEXT NOT NULL DEFAULT '[]',
            sync_id TEXT,
            updated_at_millis INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY (subject_id) REFERENCES subject_tags(id) ON DELETE SET NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE app_settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE sync_deletions (
            entity_type TEXT NOT NULL,
            sync_id TEXT NOT NULL,
            deleted_at_millis INTEGER NOT NULL,
            PRIMARY KEY (entity_type, sync_id)
          )
        ''');

        final nowMillis = DateTime.now().millisecondsSinceEpoch;
        for (final tag in _starterTags) {
          await db.insert(
            'subject_tags',
            tag
                .copyWith(
                  syncId: generateSyncUuid(),
                  updatedAtMillis: nowMillis,
                )
                .toMap(),
          );
        }
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS app_settings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        }
        if (oldVersion < 3) {
          final newPresetTags = [
            const SubjectTag(name: 'Exam', colorValue: 0xFFE53935),
            const SubjectTag(name: 'Test', colorValue: 0xFFD81B60),
          ];
          for (final tag in newPresetTags) {
            await db.insert(
              'subject_tags',
              tag.toMap(),
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
        if (oldVersion < 4) {
          await db.execute(
            'ALTER TABLE assignments ADD COLUMN priority INTEGER NOT NULL DEFAULT 1',
          );
          await db.execute(
            "ALTER TABLE assignments ADD COLUMN subtasks_json TEXT NOT NULL DEFAULT '[]'",
          );
        }
        if (oldVersion < 5) {
          await db.execute('ALTER TABLE subject_tags ADD COLUMN sync_id TEXT');
          await db.execute(
            'ALTER TABLE subject_tags ADD COLUMN updated_at_millis INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute('ALTER TABLE assignments ADD COLUMN sync_id TEXT');
          await db.execute(
            'ALTER TABLE assignments ADD COLUMN updated_at_millis INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute('''
            CREATE TABLE IF NOT EXISTS sync_deletions (
              entity_type TEXT NOT NULL,
              sync_id TEXT NOT NULL,
              deleted_at_millis INTEGER NOT NULL,
              PRIMARY KEY (entity_type, sync_id)
            )
          ''');
        }
      },
    );
  }

  // ---- Web Storage Helpers ----

  Future<SharedPreferences> _webPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(_webTagsKey)) {
      final nowMillis = DateTime.now().millisecondsSinceEpoch;
      var nextId = prefs.getInt(_webNextIdKey) ?? 1;
      final seeded = <Map<String, Object?>>[];
      for (final tag in _starterTags) {
        seeded.add(
          tag
              .copyWith(
                id: nextId++,
                syncId: generateSyncUuid(),
                updatedAtMillis: nowMillis,
              )
              .toMap(),
        );
      }
      await prefs.setString(_webTagsKey, jsonEncode(seeded));
      await prefs.setInt(_webNextIdKey, nextId);
    }
    return prefs;
  }

  Future<int> _allocateWebId(SharedPreferences prefs) async {
    final nextId = prefs.getInt(_webNextIdKey) ?? 1;
    await prefs.setInt(_webNextIdKey, nextId + 1);
    return nextId;
  }

  List<SubjectTag> _readWebTags(SharedPreferences prefs) {
    final raw = prefs.getString(_webTagsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    final list = decoded
        .whereType<Map>()
        .map((m) => SubjectTag.fromMap(Map<String, Object?>.from(m)))
        .toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  Future<void> _writeWebTags(
    SharedPreferences prefs,
    List<SubjectTag> tags,
  ) async {
    await prefs.setString(
      _webTagsKey,
      jsonEncode(tags.map((t) => t.toMap()).toList()),
    );
  }

  List<Assignment> _readWebAssignments(SharedPreferences prefs) {
    final raw = prefs.getString(_webAssignmentsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    final list = decoded
        .whereType<Map>()
        .map((m) => Assignment.fromMap(Map<String, Object?>.from(m)))
        .toList();
    list.sort((a, b) {
      if (a.isCompleted != b.isCompleted) {
        return a.isCompleted ? 1 : -1;
      }
      return a.deadline.compareTo(b.deadline);
    });
    return list;
  }

  Future<void> _writeWebAssignments(
    SharedPreferences prefs,
    List<Assignment> assignments,
  ) async {
    await prefs.setString(
      _webAssignmentsKey,
      jsonEncode(assignments.map((a) => a.toMap()).toList()),
    );
  }

  Map<String, String> _readWebSettingsMap(SharedPreferences prefs) {
    final raw = prefs.getString(_webSettingsKey);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return {};
    final map = <String, String>{};
    decoded.forEach((k, v) {
      if (k is String && v != null) {
        map[k] = v.toString();
      }
    });
    return map;
  }

  Future<void> _writeWebSettingsMap(
    SharedPreferences prefs,
    Map<String, String> map,
  ) async {
    await prefs.setString(_webSettingsKey, jsonEncode(map));
  }

  List<SyncDeletionRecord> _readWebDeletions(SharedPreferences prefs) {
    final raw = prefs.getString(_webDeletionsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map>()
        .map((m) => SyncDeletionRecord.fromJson(Map<String, dynamic>.from(m)))
        .where((d) => d.entityType.isNotEmpty && d.syncId.isNotEmpty)
        .toList();
  }

  Future<void> _writeWebDeletions(
    SharedPreferences prefs,
    List<SyncDeletionRecord> deletions,
  ) async {
    await prefs.setString(
      _webDeletionsKey,
      jsonEncode(deletions.map((d) => d.toJson()).toList()),
    );
  }

  void _recordWebDeletion(
    List<SyncDeletionRecord> deletions,
    String entityType,
    String? syncId,
  ) {
    if (syncId == null || syncId.isEmpty) return;
    deletions.removeWhere(
      (d) => d.entityType == entityType && d.syncId == syncId,
    );
    deletions.add(
      SyncDeletionRecord(
        entityType: entityType,
        syncId: syncId,
        deletedAtMillis: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  // ---- Subject Tags ----

  Future<List<SubjectTag>> getSubjectTags() async {
    if (kIsWeb) {
      final prefs = await _webPrefs();
      return _readWebTags(prefs);
    }
    final db = await database;
    final rows = await db.query(
      'subject_tags',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(SubjectTag.fromMap).toList();
  }

  Future<SubjectTag> insertSubjectTag(SubjectTag tag) async {
    final nowMillis = DateTime.now().millisecondsSinceEpoch;
    final prepared = tag.copyWith(
      syncId: (tag.syncId != null && tag.syncId!.isNotEmpty)
          ? tag.syncId
          : generateSyncUuid(),
      updatedAtMillis: tag.updatedAtMillis > 0 ? tag.updatedAtMillis : nowMillis,
    );

    if (kIsWeb) {
      final prefs = await _webPrefs();
      final tags = _readWebTags(prefs);
      final lowerName = prepared.name.trim().toLowerCase();
      if (tags.any((t) => t.name.trim().toLowerCase() == lowerName)) {
        throw StateError('Subject tag already exists.');
      }
      final saved = prepared.copyWith(id: await _allocateWebId(prefs));
      tags.add(saved);
      await _writeWebTags(prefs, tags);
      return saved;
    }

    final db = await database;
    final id = await db.insert(
      'subject_tags',
      prepared.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
    return prepared.copyWith(id: id);
  }

  Future<void> updateSubjectTag(
    SubjectTag tag, {
    bool preserveTimestamp = false,
  }) async {
    final prepared = tag.copyWith(
      syncId: (tag.syncId != null && tag.syncId!.isNotEmpty)
          ? tag.syncId
          : generateSyncUuid(),
      updatedAtMillis: preserveTimestamp
          ? tag.updatedAtMillis
          : DateTime.now().millisecondsSinceEpoch,
    );

    if (kIsWeb) {
      final prefs = await _webPrefs();
      final tags = _readWebTags(prefs);
      final lowerName = prepared.name.trim().toLowerCase();
      if (tags.any(
        (t) => t.id != prepared.id && t.name.trim().toLowerCase() == lowerName,
      )) {
        throw StateError('Subject tag already exists.');
      }
      final idx = tags.indexWhere((t) => t.id == prepared.id);
      if (idx >= 0) {
        tags[idx] = prepared;
        await _writeWebTags(prefs, tags);
      }
      return;
    }

    final db = await database;
    await db.update(
      'subject_tags',
      prepared.toMap(),
      where: 'id = ?',
      whereArgs: [prepared.id],
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<void> deleteSubjectTag(
    int id, {
    bool recordDeletion = true,
  }) async {
    if (kIsWeb) {
      final prefs = await _webPrefs();
      final tags = _readWebTags(prefs);
      final idx = tags.indexWhere((t) => t.id == id);
      if (idx < 0) return;
      final removed = tags.removeAt(idx);
      await _writeWebTags(prefs, tags);

      // Mimic ON DELETE SET NULL on assignments
      final assignments = _readWebAssignments(prefs);
      var changed = false;
      for (var i = 0; i < assignments.length; i++) {
        if (assignments[i].subjectId == id) {
          assignments[i] = assignments[i].copyWith(clearSubjectId: true);
          changed = true;
        }
      }
      if (changed) {
        await _writeWebAssignments(prefs, assignments);
      }

      if (recordDeletion &&
          removed.syncId != null &&
          removed.syncId!.isNotEmpty) {
        final deletions = _readWebDeletions(prefs);
        _recordWebDeletion(deletions, 'subject_tag', removed.syncId);
        await _writeWebDeletions(prefs, deletions);
      }
      return;
    }

    final db = await database;
    await db.transaction((txn) async {
      if (recordDeletion) {
        final rows = await txn.query(
          'subject_tags',
          columns: ['sync_id'],
          where: 'id = ?',
          whereArgs: [id],
        );
        if (rows.isNotEmpty) {
          final syncId = rows.first['sync_id'] as String?;
          if (syncId != null && syncId.isNotEmpty) {
            await txn.insert(
              'sync_deletions',
              {
                'entity_type': 'subject_tag',
                'sync_id': syncId,
                'deleted_at_millis': DateTime.now().millisecondsSinceEpoch,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }
      await txn.delete('subject_tags', where: 'id = ?', whereArgs: [id]);
    });
  }

  // ---- Assignments ----

  Future<List<Assignment>> getAssignments() async {
    if (kIsWeb) {
      final prefs = await _webPrefs();
      return _readWebAssignments(prefs);
    }
    final db = await database;
    final rows = await db.query(
      'assignments',
      orderBy: 'is_completed ASC, deadline_millis ASC',
    );
    return rows.map(Assignment.fromMap).toList();
  }

  Future<Assignment> insertAssignment(Assignment assignment) async {
    final nowMillis = DateTime.now().millisecondsSinceEpoch;
    final prepared = assignment.copyWith(
      syncId: (assignment.syncId != null && assignment.syncId!.isNotEmpty)
          ? assignment.syncId
          : generateSyncUuid(),
      updatedAtMillis:
          assignment.updatedAtMillis > 0 ? assignment.updatedAtMillis : nowMillis,
    );

    if (kIsWeb) {
      final prefs = await _webPrefs();
      final assignments = _readWebAssignments(prefs);
      final saved = prepared.copyWith(id: await _allocateWebId(prefs));
      assignments.add(saved);
      await _writeWebAssignments(prefs, assignments);
      return saved;
    }

    final db = await database;
    final id = await db.insert('assignments', prepared.toMap());
    return prepared.copyWith(id: id);
  }

  Future<void> updateAssignment(
    Assignment assignment, {
    bool preserveTimestamp = false,
  }) async {
    final prepared = assignment.copyWith(
      syncId: (assignment.syncId != null && assignment.syncId!.isNotEmpty)
          ? assignment.syncId
          : generateSyncUuid(),
      updatedAtMillis: preserveTimestamp
          ? assignment.updatedAtMillis
          : DateTime.now().millisecondsSinceEpoch,
    );

    if (kIsWeb) {
      final prefs = await _webPrefs();
      final assignments = _readWebAssignments(prefs);
      final idx = assignments.indexWhere((a) => a.id == prepared.id);
      if (idx >= 0) {
        assignments[idx] = prepared;
        await _writeWebAssignments(prefs, assignments);
      }
      return;
    }

    final db = await database;
    await db.update(
      'assignments',
      prepared.toMap(),
      where: 'id = ?',
      whereArgs: [prepared.id],
    );
  }

  Future<void> deleteAssignment(
    int id, {
    bool recordDeletion = true,
  }) async {
    if (kIsWeb) {
      final prefs = await _webPrefs();
      final assignments = _readWebAssignments(prefs);
      final idx = assignments.indexWhere((a) => a.id == id);
      if (idx < 0) return;
      final removed = assignments.removeAt(idx);
      await _writeWebAssignments(prefs, assignments);

      if (recordDeletion &&
          removed.syncId != null &&
          removed.syncId!.isNotEmpty) {
        final deletions = _readWebDeletions(prefs);
        _recordWebDeletion(deletions, 'assignment', removed.syncId);
        await _writeWebDeletions(prefs, deletions);
      }
      return;
    }

    final db = await database;
    await db.transaction((txn) async {
      if (recordDeletion) {
        final rows = await txn.query(
          'assignments',
          columns: ['sync_id'],
          where: 'id = ?',
          whereArgs: [id],
        );
        if (rows.isNotEmpty) {
          final syncId = rows.first['sync_id'] as String?;
          if (syncId != null && syncId.isNotEmpty) {
            await txn.insert(
              'sync_deletions',
              {
                'entity_type': 'assignment',
                'sync_id': syncId,
                'deleted_at_millis': DateTime.now().millisecondsSinceEpoch,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }
      await txn.delete('assignments', where: 'id = ?', whereArgs: [id]);
    });
  }

  // ---- App Settings ----

  Future<AppSettings> getAppSettings() async {
    if (kIsWeb) {
      final prefs = await _webPrefs();
      return AppSettings.fromKeyValues(_readWebSettingsMap(prefs));
    }
    final db = await database;
    final rows = await db.query('app_settings');
    final map = <String, String>{};
    for (final row in rows) {
      final key = row['key'] as String?;
      final value = row['value'] as String?;
      if (key != null && value != null) {
        map[key] = value;
      }
    }
    return AppSettings.fromKeyValues(map);
  }

  Future<void> saveAppSettings(AppSettings settings) async {
    if (kIsWeb) {
      final prefs = await _webPrefs();
      final map = _readWebSettingsMap(prefs);
      final nextValues = settings.toKeyValues();
      map.addAll(nextValues);
      if (settings.classroomLastSyncMillis == null) {
        map.remove('classroom_last_sync_millis');
      }
      if (settings.cloudLastSyncMillis == null) {
        map.remove('cloud_last_sync_millis');
      }
      await _writeWebSettingsMap(prefs, map);
      return;
    }

    final db = await database;
    final batch = db.batch();
    for (final entry in settings.toKeyValues().entries) {
      batch.insert(
        'app_settings',
        {'key': entry.key, 'value': entry.value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    if (settings.classroomLastSyncMillis == null) {
      batch.delete(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['classroom_last_sync_millis'],
      );
    }
    if (settings.cloudLastSyncMillis == null) {
      batch.delete(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['cloud_last_sync_millis'],
      );
    }
    await batch.commit(noResult: true);
  }

  // ---- Sync Helpers ----

  Future<void> ensureSyncIds() async {
    final nowMillis = DateTime.now().millisecondsSinceEpoch;
    if (kIsWeb) {
      final prefs = await _webPrefs();
      final tags = _readWebTags(prefs);
      var tagsChanged = false;
      for (var i = 0; i < tags.length; i++) {
        final t = tags[i];
        if (t.syncId == null || t.syncId!.isEmpty || t.updatedAtMillis <= 0) {
          tags[i] = t.copyWith(
            syncId: (t.syncId != null && t.syncId!.isNotEmpty)
                ? t.syncId
                : generateSyncUuid(),
            updatedAtMillis: t.updatedAtMillis > 0 ? t.updatedAtMillis : nowMillis,
          );
          tagsChanged = true;
        }
      }
      if (tagsChanged) {
        await _writeWebTags(prefs, tags);
      }

      final assignments = _readWebAssignments(prefs);
      var assignmentsChanged = false;
      for (var i = 0; i < assignments.length; i++) {
        final a = assignments[i];
        if (a.syncId == null || a.syncId!.isEmpty || a.updatedAtMillis <= 0) {
          assignments[i] = a.copyWith(
            syncId: (a.syncId != null && a.syncId!.isNotEmpty)
                ? a.syncId
                : generateSyncUuid(),
            updatedAtMillis: a.updatedAtMillis > 0 ? a.updatedAtMillis : nowMillis,
          );
          assignmentsChanged = true;
        }
      }
      if (assignmentsChanged) {
        await _writeWebAssignments(prefs, assignments);
      }
      return;
    }

    final db = await database;
    await db.transaction((txn) async {
      final tagRows = await txn.query(
        'subject_tags',
        columns: ['id', 'sync_id', 'updated_at_millis'],
        where: "sync_id IS NULL OR sync_id = '' OR updated_at_millis <= 0",
      );
      for (final row in tagRows) {
        final id = row['id'] as int;
        final existingSyncId = row['sync_id'] as String?;
        final existingUpdated =
            (row['updated_at_millis'] as num?)?.toInt() ?? 0;
        await txn.update(
          'subject_tags',
          {
            'sync_id': (existingSyncId != null && existingSyncId.isNotEmpty)
                ? existingSyncId
                : generateSyncUuid(),
            'updated_at_millis': existingUpdated > 0 ? existingUpdated : nowMillis,
          },
          where: 'id = ?',
          whereArgs: [id],
        );
      }

      final assignmentRows = await txn.query(
        'assignments',
        columns: ['id', 'sync_id', 'updated_at_millis'],
        where: "sync_id IS NULL OR sync_id = '' OR updated_at_millis <= 0",
      );
      for (final row in assignmentRows) {
        final id = row['id'] as int;
        final existingSyncId = row['sync_id'] as String?;
        final existingUpdated =
            (row['updated_at_millis'] as num?)?.toInt() ?? 0;
        await txn.update(
          'assignments',
          {
            'sync_id': (existingSyncId != null && existingSyncId.isNotEmpty)
                ? existingSyncId
                : generateSyncUuid(),
            'updated_at_millis': existingUpdated > 0 ? existingUpdated : nowMillis,
          },
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });
  }

  Future<List<SyncDeletionRecord>> getPendingDeletions() async {
    if (kIsWeb) {
      final prefs = await _webPrefs();
      return _readWebDeletions(prefs);
    }
    final db = await database;
    final rows = await db.query('sync_deletions');
    return rows
        .map(
          (r) => SyncDeletionRecord(
            entityType: r['entity_type'] as String,
            syncId: r['sync_id'] as String,
            deletedAtMillis: (r['deleted_at_millis'] as num).toInt(),
          ),
        )
        .toList();
  }

  Future<void> clearPendingDeletions(List<SyncDeletionRecord> records) async {
    if (records.isEmpty) return;
    if (kIsWeb) {
      final prefs = await _webPrefs();
      final deletions = _readWebDeletions(prefs);
      final toRemove =
          records.map((r) => '${r.entityType}|${r.syncId}').toSet();
      deletions.removeWhere(
        (d) => toRemove.contains('${d.entityType}|${d.syncId}'),
      );
      await _writeWebDeletions(prefs, deletions);
      return;
    }
    final db = await database;
    final batch = db.batch();
    for (final r in records) {
      batch.delete(
        'sync_deletions',
        where: 'entity_type = ? AND sync_id = ?',
        whereArgs: [r.entityType, r.syncId],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<Set<String>> getKnownCloudIds(String key) async {
    String? raw;
    if (kIsWeb) {
      final prefs = await _webPrefs();
      raw = _readWebSettingsMap(prefs)[key];
    } else {
      final db = await database;
      final rows = await db.query(
        'app_settings',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [key],
      );
      if (rows.isNotEmpty) {
        raw = rows.first['value'] as String?;
      }
    }
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<String>().where((s) => s.isNotEmpty).toSet();
      }
    } catch (_) {}
    return <String>{};
  }

  Future<void> saveKnownCloudIds(String key, Set<String> ids) async {
    final encoded = jsonEncode(ids.toList());
    if (kIsWeb) {
      final prefs = await _webPrefs();
      final map = _readWebSettingsMap(prefs);
      map[key] = encoded;
      await _writeWebSettingsMap(prefs, map);
      return;
    }
    final db = await database;
    await db.insert(
      'app_settings',
      {'key': key, 'value': encoded},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteAssignmentBySyncId(String syncId) async {
    if (kIsWeb) {
      final prefs = await _webPrefs();
      final assignments = _readWebAssignments(prefs);
      assignments.removeWhere((a) => a.syncId == syncId);
      await _writeWebAssignments(prefs, assignments);
      return;
    }
    final db = await database;
    await db.delete('assignments', where: 'sync_id = ?', whereArgs: [syncId]);
  }

  Future<void> deleteSubjectTagBySyncId(String syncId) async {
    if (kIsWeb) {
      final prefs = await _webPrefs();
      final tags = _readWebTags(prefs);
      final removedIds = tags
          .where((t) => t.syncId == syncId)
          .map((t) => t.id)
          .whereType<int>()
          .toSet();
      tags.removeWhere((t) => t.syncId == syncId);
      await _writeWebTags(prefs, tags);

      if (removedIds.isNotEmpty) {
        final assignments = _readWebAssignments(prefs);
        var changed = false;
        for (var i = 0; i < assignments.length; i++) {
          if (assignments[i].subjectId != null &&
              removedIds.contains(assignments[i].subjectId)) {
            assignments[i] = assignments[i].copyWith(clearSubjectId: true);
            changed = true;
          }
        }
        if (changed) {
          await _writeWebAssignments(prefs, assignments);
        }
      }
      return;
    }
    final db = await database;
    await db.delete('subject_tags', where: 'sync_id = ?', whereArgs: [syncId]);
  }

  // ---- Backup & Restore ----

  Future<RestoreSummary> restoreFromBackup(
    BackupData backup, {
    required RestoreMode mode,
    bool restoreSettings = false,
  }) async {
    final nowMillis = DateTime.now().millisecondsSinceEpoch;
    if (kIsWeb) {
      final prefs = await _webPrefs();
      var tags = _readWebTags(prefs);
      var assignments = _readWebAssignments(prefs);
      final deletions = _readWebDeletions(prefs);

      if (mode == RestoreMode.replace) {
        for (final a in assignments) {
          _recordWebDeletion(deletions, 'assignment', a.syncId);
        }
        for (final t in tags) {
          _recordWebDeletion(deletions, 'subject_tag', t.syncId);
        }
        tags = [];
        assignments = [];
      }

      final localTagIdByLowerName = <String, int>{};
      for (final t in tags) {
        if (t.id != null) {
          localTagIdByLowerName[t.name.trim().toLowerCase()] = t.id!;
        }
      }

      final mappedTagIdByBackupId = <int, int>{};
      var tagsAdded = 0;
      for (final tag in backup.tags) {
        final normalizedName = tag.name.trim();
        if (normalizedName.isEmpty) continue;
        final lower = normalizedName.toLowerCase();

        int localId;
        if (localTagIdByLowerName.containsKey(lower)) {
          localId = localTagIdByLowerName[lower]!;
        } else {
          localId = await _allocateWebId(prefs);
          tags.add(
            SubjectTag(
              id: localId,
              name: normalizedName,
              colorValue: tag.colorValue,
              syncId: generateSyncUuid(),
              updatedAtMillis: nowMillis,
            ),
          );
          localTagIdByLowerName[lower] = localId;
          tagsAdded++;
        }
        if (tag.id != null) {
          mappedTagIdByBackupId[tag.id!] = localId;
        }
      }

      final existingKeys = <String>{};
      if (mode == RestoreMode.merge) {
        for (final a in assignments) {
          existingKeys.add(
            '${a.title.trim().toLowerCase()}|${a.deadline.millisecondsSinceEpoch}',
          );
        }
      }

      var assignmentsImported = 0;
      var duplicatesSkipped = 0;
      for (final assignment in backup.assignments) {
        final key =
            '${assignment.title.trim().toLowerCase()}|${assignment.deadline.millisecondsSinceEpoch}';
        if (mode == RestoreMode.merge && existingKeys.contains(key)) {
          duplicatesSkipped++;
          continue;
        }

        int? resolvedSubjectId;
        if (assignment.subjectId != null) {
          resolvedSubjectId = mappedTagIdByBackupId[assignment.subjectId!];
          if (resolvedSubjectId == null) {
            final exportedName = backup.exportedTagNamesById[assignment.subjectId!];
            if (exportedName != null) {
              resolvedSubjectId =
                  localTagIdByLowerName[exportedName.trim().toLowerCase()];
            }
          }
        }

        final newId = await _allocateWebId(prefs);
        assignments.add(
          assignment.copyWith(
            id: newId,
            subjectId: resolvedSubjectId,
            clearSubjectId: resolvedSubjectId == null,
            clearCalendarEventId: true,
            syncId: generateSyncUuid(),
            updatedAtMillis: nowMillis,
          ),
        );
        existingKeys.add(key);
        assignmentsImported++;
      }

      await _writeWebTags(prefs, tags);
      await _writeWebAssignments(prefs, assignments);
      await _writeWebDeletions(prefs, deletions);

      var settingsRestored = false;
      if (restoreSettings && backup.settings != null) {
        await saveAppSettings(backup.settings!);
        settingsRestored = true;
      }

      return RestoreSummary(
        tagsAdded: tagsAdded,
        assignmentsImported: assignmentsImported,
        duplicatesSkipped: duplicatesSkipped,
        settingsRestored: settingsRestored,
      );
    }

    final db = await database;

    return db.transaction((txn) async {
      if (mode == RestoreMode.replace) {
        final oldAssignments = await txn.query(
          'assignments',
          columns: ['sync_id'],
        );
        for (final row in oldAssignments) {
          final syncId = row['sync_id'] as String?;
          if (syncId != null && syncId.isNotEmpty) {
            await txn.insert(
              'sync_deletions',
              {
                'entity_type': 'assignment',
                'sync_id': syncId,
                'deleted_at_millis': nowMillis,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
        final oldTags = await txn.query('subject_tags', columns: ['sync_id']);
        for (final row in oldTags) {
          final syncId = row['sync_id'] as String?;
          if (syncId != null && syncId.isNotEmpty) {
            await txn.insert(
              'sync_deletions',
              {
                'entity_type': 'subject_tag',
                'sync_id': syncId,
                'deleted_at_millis': nowMillis,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
        await txn.delete('assignments');
        await txn.delete('subject_tags');
      }

      // Build map of existing tags by lowercase name -> local DB id
      final existingTagRows = await txn.query('subject_tags');
      final localTagIdByLowerName = <String, int>{};
      for (final row in existingTagRows) {
        final id = row['id'] as int?;
        final name = (row['name'] as String?)?.trim().toLowerCase();
        if (id != null && name != null && name.isNotEmpty) {
          localTagIdByLowerName[name] = id;
        }
      }

      // Map backup tag IDs to local DB tag IDs
      final mappedTagIdByBackupId = <int, int>{};
      var tagsAdded = 0;

      for (final tag in backup.tags) {
        final normalizedName = tag.name.trim();
        if (normalizedName.isEmpty) continue;
        final lower = normalizedName.toLowerCase();

        int localId;
        if (localTagIdByLowerName.containsKey(lower)) {
          localId = localTagIdByLowerName[lower]!;
        } else {
          localId = await txn.insert('subject_tags', {
            'name': normalizedName,
            'color_value': tag.colorValue,
            'sync_id': generateSyncUuid(),
            'updated_at_millis': nowMillis,
          });
          localTagIdByLowerName[lower] = localId;
          tagsAdded++;
        }

        if (tag.id != null) {
          mappedTagIdByBackupId[tag.id!] = localId;
        }
      }

      // Track existing assignments in merge mode to avoid exact duplicates
      final existingKeys = <String>{};
      if (mode == RestoreMode.merge) {
        final existingAssignments = await txn.query(
          'assignments',
          columns: ['title', 'deadline_millis'],
        );
        for (final row in existingAssignments) {
          final title = (row['title'] as String?)?.trim().toLowerCase() ?? '';
          final deadline = row['deadline_millis'] as int? ?? 0;
          existingKeys.add('$title|$deadline');
        }
      }

      var assignmentsImported = 0;
      var duplicatesSkipped = 0;

      for (final assignment in backup.assignments) {
        final key =
            '${assignment.title.trim().toLowerCase()}|${assignment.deadline.millisecondsSinceEpoch}';
        if (mode == RestoreMode.merge && existingKeys.contains(key)) {
          duplicatesSkipped++;
          continue;
        }

        int? resolvedSubjectId;
        if (assignment.subjectId != null) {
          resolvedSubjectId = mappedTagIdByBackupId[assignment.subjectId!];
          if (resolvedSubjectId == null) {
            final exportedName = backup.exportedTagNamesById[assignment.subjectId!];
            if (exportedName != null) {
              resolvedSubjectId =
                  localTagIdByLowerName[exportedName.trim().toLowerCase()];
            }
          }
        }

        final toInsert = assignment.copyWith(
          id: null,
          subjectId: resolvedSubjectId,
          clearSubjectId: resolvedSubjectId == null,
          clearCalendarEventId: true,
          syncId: generateSyncUuid(),
          updatedAtMillis: nowMillis,
        );
        final map = toInsert.toMap()..remove('id');
        await txn.insert('assignments', map);
        existingKeys.add(key);
        assignmentsImported++;
      }

      var settingsRestored = false;
      if (restoreSettings && backup.settings != null) {
        final batch = txn.batch();
        for (final entry in backup.settings!.toKeyValues().entries) {
          batch.insert(
            'app_settings',
            {'key': entry.key, 'value': entry.value},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
        settingsRestored = true;
      }

      return RestoreSummary(
        tagsAdded: tagsAdded,
        assignmentsImported: assignmentsImported,
        duplicatesSkipped: duplicatesSkipped,
        settingsRestored: settingsRestored,
      );
    });
  }

  // ---- Classroom Calendar Import ----

  Future<ClassroomImportSummary> importCalendarEvents(
    List<DeviceCalendarEvent> events,
  ) async {
    if (events.isEmpty) {
      return const ClassroomImportSummary(
        importedCount: 0,
        skippedCount: 0,
        tagsAdded: 0,
      );
    }

    if (kIsWeb) {
      return const ClassroomImportSummary(
        importedCount: 0,
        skippedCount: 0,
        tagsAdded: 0,
      );
    }

    final db = await database;
    return db.transaction((txn) async {
      final existingTagRows = await txn.query('subject_tags');
      final localTagIdByLowerName = <String, int>{};
      for (final row in existingTagRows) {
        final id = row['id'] as int?;
        final name = (row['name'] as String?)?.trim().toLowerCase();
        if (id != null && name != null && name.isNotEmpty) {
          localTagIdByLowerName[name] = id;
        }
      }

      final existingAssignmentRows = await txn.query(
        'assignments',
        columns: ['calendar_event_id', 'title', 'deadline_millis'],
      );
      final existingSourceKeys = <String>{};
      final existingTitleDeadlines = <String>{};
      for (final row in existingAssignmentRows) {
        final calEventId = row['calendar_event_id'] as String?;
        if (calEventId != null && calEventId.isNotEmpty) {
          existingSourceKeys.add(calEventId);
        }
        final title = (row['title'] as String?)?.trim().toLowerCase() ?? '';
        final deadlineMillis = row['deadline_millis'] as int? ?? 0;
        if (title.isNotEmpty) {
          existingTitleDeadlines.add('$title|$deadlineMillis');
        }
      }

      final sourceKeys = ClassroomCalendarService.buildSourceKeys(events);
      final nowMillis = DateTime.now().millisecondsSinceEpoch;
      var importedCount = 0;
      var skippedCount = 0;
      var tagsAdded = 0;

      for (var i = 0; i < events.length; i++) {
        final event = events[i];
        final title = event.cleanedTitle;
        if (title.isEmpty) continue;

        final deadline = event.resolvedDeadline;
        final deadlineMillis = deadline.millisecondsSinceEpoch;
        final sourceKey = sourceKeys[i];
        final titleKey = '${title.toLowerCase()}|$deadlineMillis';

        if (existingSourceKeys.contains(sourceKey) ||
            existingTitleDeadlines.contains(titleKey)) {
          skippedCount++;
          continue;
        }

        int? resolvedSubjectId;
        final tagName = event.calendarName.trim();
        if (tagName.isNotEmpty) {
          final lowerTagName = tagName.toLowerCase();
          if (localTagIdByLowerName.containsKey(lowerTagName)) {
            resolvedSubjectId = localTagIdByLowerName[lowerTagName];
          } else {
            final newTagId = await txn.insert('subject_tags', {
              'name': tagName,
              'color_value': ClassroomCalendarService.normalizeColor(
                event.calendarColorValue,
                tagName,
              ),
              'sync_id': generateSyncUuid(),
              'updated_at_millis': nowMillis,
            });
            localTagIdByLowerName[lowerTagName] = newTagId;
            resolvedSubjectId = newTagId;
            tagsAdded++;
          }
        }

        await txn.insert('assignments', {
          'title': title,
          'description': event.description.trim(),
          'deadline_millis': deadlineMillis,
          'subject_id': resolvedSubjectId,
          'is_completed': 0,
          'calendar_event_id': sourceKey,
          'created_at_millis': nowMillis,
          'priority': AssignmentPriority.medium.dbValue,
          'subtasks_json': '[]',
          'sync_id': generateSyncUuid(),
          'updated_at_millis': nowMillis,
        });

        existingSourceKeys.add(sourceKey);
        existingTitleDeadlines.add(titleKey);
        importedCount++;
      }

      return ClassroomImportSummary(
        importedCount: importedCount,
        skippedCount: skippedCount,
        tagsAdded: tagsAdded,
      );
    });
  }
}
