import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// SQLite connection and sync-ready schema initializer for TapTrack.
class AppDatabase {
  AppDatabase._(this.raw);

  final Database raw;

  static Future<AppDatabase> openInMemory() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        singleInstance: false,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
      ),
    );
    return AppDatabase._(db);
  }

  static Future<AppDatabase> openDefault({String fileName = 'taptrack.db'}) async {
    final dir = await getDatabasesPath();
    final fullPath = p.join(dir, fileName);
    final db = await openDatabase(
      fullPath,
      version: 1,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
    );
    return AppDatabase._(db);
  }

  static Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE professors (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        department TEXT NOT NULL,
        email TEXT,
        pin_hash TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE courses (
        id TEXT PRIMARY KEY,
        professor_id TEXT NOT NULL REFERENCES professors(id) ON DELETE CASCADE,
        code TEXT NOT NULL,
        section TEXT NOT NULL,
        title TEXT NOT NULL,
        color_token TEXT NOT NULL,
        join_code TEXT NOT NULL,
        grace_minutes INTEGER NOT NULL DEFAULT 15,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE schedules (
        id TEXT PRIMARY KEY,
        course_id TEXT NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
        day_of_week INTEGER NOT NULL,
        start_time TEXT NOT NULL,
        end_time TEXT NOT NULL,
        room TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE students (
        id TEXT PRIMARY KEY,
        sr_code TEXT NOT NULL UNIQUE,
        full_name TEXT NOT NULL,
        program TEXT NOT NULL,
        nfc_uid TEXT UNIQUE,
        nfc_uid_hash TEXT,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE enrollments (
        id TEXT PRIMARY KEY,
        course_id TEXT NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
        student_id TEXT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        UNIQUE(course_id, student_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE sessions (
        id TEXT PRIMARY KEY,
        course_id TEXT NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
        started_at TEXT NOT NULL,
        closed_at TEXT,
        late_cutoff_minutes INTEGER NOT NULL DEFAULT 15,
        pdf_path TEXT,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE attendance_logs (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
        student_id TEXT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
        status TEXT NOT NULL,
        method TEXT NOT NULL,
        tapped_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        UNIQUE(session_id, student_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE pending_registrations (
        id TEXT PRIMARY KEY,
        course_id TEXT REFERENCES courses(id) ON DELETE SET NULL,
        sr_code TEXT NOT NULL,
        full_name TEXT NOT NULL,
        program TEXT NOT NULL,
        nfc_uid TEXT,
        status TEXT NOT NULL DEFAULT 'pending',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_students_nfc_uid ON students(nfc_uid)',
    );
    await db.execute(
      'CREATE INDEX idx_schedules_day ON schedules(day_of_week)',
    );
    await db.execute(
      'CREATE INDEX idx_sessions_course ON sessions(course_id)',
    );
    await db.execute(
      'CREATE INDEX idx_logs_session ON attendance_logs(session_id)',
    );
  }

  Future<void> close() => raw.close();
}
