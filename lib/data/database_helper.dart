import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/app_settings.dart';
import '../models/assignment.dart';
import '../models/subject_tag.dart';
import '../services/backup_service.dart';
import '../services/classroom_calendar_service.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'assignment_tracker.db');

    return openDatabase(
      fullPath,
      version: 4,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE subject_tags (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL UNIQUE COLLATE NOCASE,
            color_value INTEGER NOT NULL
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
            FOREIGN KEY (subject_id) REFERENCES subject_tags(id) ON DELETE SET NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE app_settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');

        // Seed starter subject tags that users can freely edit or delete
        final starterTags = [
          const SubjectTag(name: 'Mathematics', colorValue: 0xFF3F51B5),
          const SubjectTag(name: 'Science', colorValue: 0xFF00897B),
          const SubjectTag(name: 'English', colorValue: 0xFFFB8C00),
          const SubjectTag(name: 'Computer Science', colorValue: 0xFF8E24AA),
          const SubjectTag(name: 'Exam', colorValue: 0xFFE53935),
          const SubjectTag(name: 'Test', colorValue: 0xFFD81B60),
        ];
        for (final tag in starterTags) {
          await db.insert('subject_tags', tag.toMap());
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
      },
    );
  }

  // ---- Subject Tags ----

  Future<List<SubjectTag>> getSubjectTags() async {
    final db = await database;
    final rows = await db.query('subject_tags', orderBy: 'name COLLATE NOCASE ASC');
    return rows.map(SubjectTag.fromMap).toList();
  }

  Future<SubjectTag> insertSubjectTag(SubjectTag tag) async {
    final db = await database;
    final id = await db.insert(
      'subject_tags',
      tag.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
    return tag.copyWith(id: id);
  }

  Future<void> updateSubjectTag(SubjectTag tag) async {
    final db = await database;
    await db.update(
      'subject_tags',
      tag.toMap(),
      where: 'id = ?',
      whereArgs: [tag.id],
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<void> deleteSubjectTag(int id) async {
    final db = await database;
    await db.delete('subject_tags', where: 'id = ?', whereArgs: [id]);
  }

  // ---- Assignments ----

  Future<List<Assignment>> getAssignments() async {
    final db = await database;
    final rows = await db.query(
      'assignments',
      orderBy: 'is_completed ASC, deadline_millis ASC',
    );
    return rows.map(Assignment.fromMap).toList();
  }

  Future<Assignment> insertAssignment(Assignment assignment) async {
    final db = await database;
    final id = await db.insert('assignments', assignment.toMap());
    return assignment.copyWith(id: id);
  }

  Future<void> updateAssignment(Assignment assignment) async {
    final db = await database;
    await db.update(
      'assignments',
      assignment.toMap(),
      where: 'id = ?',
      whereArgs: [assignment.id],
    );
  }

  Future<void> deleteAssignment(int id) async {
    final db = await database;
    await db.delete('assignments', where: 'id = ?', whereArgs: [id]);
  }

  // ---- App Settings ----

  Future<AppSettings> getAppSettings() async {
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
    final db = await database;
    final batch = db.batch();
    for (final entry in settings.toKeyValues().entries) {
      batch.insert(
        'app_settings',
        {'key': entry.key, 'value': entry.value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  // ---- Backup & Restore ----

  Future<RestoreSummary> restoreFromBackup(
    BackupData backup, {
    required RestoreMode mode,
    bool restoreSettings = false,
  }) async {
    final db = await database;

    return db.transaction((txn) async {
      if (mode == RestoreMode.replace) {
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
