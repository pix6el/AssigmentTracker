import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/app_settings.dart';
import '../models/assignment.dart';
import '../models/subject_tag.dart';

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
}
