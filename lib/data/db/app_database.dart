import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// SQLite connection and sync-ready schema initializer for TapTrack.
class AppDatabase {
  AppDatabase._(this.raw);

  final Database raw;
  static const _schemaVersion = 6;

  static Future<AppDatabase> openInMemory() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: _schemaVersion,
        singleInstance: false,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return AppDatabase._(db);
  }

  static Future<AppDatabase> openDefault({
    String fileName = 'taptrack.db',
  }) async {
    final dir = await getDatabasesPath();
    final fullPath = p.join(dir, fileName);
    final db = await openDatabase(
      fullPath,
      version: _schemaVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return AppDatabase._(db);
  }

  static Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> _onUpgrade(Database db, int from, int to) async {
    if (from < 2) {
      await db.execute(
        "ALTER TABLE students ADD COLUMN section TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE students ADD COLUMN local_account INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        "ALTER TABLE pending_registrations ADD COLUMN section TEXT NOT NULL DEFAULT ''",
      );
      await _createStudentSchedules(db);
    }
    if (from < 3) {
      // Stage 1 used this reserved SR code for its built-in local Student Mode
      // profile. Preserve normal roster and attendance records as roster data.
      await db.rawUpdate('''
        UPDATE students
        SET local_account = 1
        WHERE sr_code = '00-00000'
          AND deleted_at IS NULL
          AND local_account = 0
          AND nfc_uid IS NULL
          AND NOT EXISTS (SELECT 1 FROM enrollments e WHERE e.student_id = students.id)
          AND NOT EXISTS (SELECT 1 FROM attendance_logs a WHERE a.student_id = students.id)
      ''');
    }
    if (from < 4) await _createProfilePhotos(db);
    if (from < 5) await _createStudentScheduleCache(db);
    if (from < 6) {
      await db.execute('ALTER TABLE students ADD COLUMN name_parts TEXT');
    }
  }

  static Future<void> _createStudentScheduleCache(Database db) => db.execute('''
    CREATE TABLE student_schedule_cache (
      student_id TEXT PRIMARY KEY REFERENCES students(id) ON DELETE CASCADE,
      etag TEXT NOT NULL,
      schedules TEXT NOT NULL
    )
  ''');

  static Future<void> _createProfilePhotos(Database db) => db.execute('''
    CREATE TABLE profile_photos (
      account_id TEXT PRIMARY KEY,
      image BLOB NOT NULL
    )
  ''');

  static Future<void> _createStudentSchedules(Database db) => db.execute('''
    CREATE TABLE student_schedules (
      id TEXT PRIMARY KEY,
      student_id TEXT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
      course_code TEXT NOT NULL,
      course_section TEXT NOT NULL,
      course_title TEXT NOT NULL,
      day_of_week INTEGER NOT NULL,
      start_time TEXT NOT NULL,
      end_time TEXT NOT NULL,
      room TEXT NOT NULL,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(student_id, course_code, course_section, day_of_week, start_time)
    )
  ''');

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
        name_parts TEXT,
        program TEXT NOT NULL,
        section TEXT NOT NULL DEFAULT '',
        local_account INTEGER NOT NULL DEFAULT 0,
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
        section TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'pending',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    await _createStudentSchedules(db);
    await _createProfilePhotos(db);
    await _createStudentScheduleCache(db);
    await db.execute('CREATE INDEX idx_students_nfc_uid ON students(nfc_uid)');
    await db.execute(
      'CREATE INDEX idx_schedules_day ON schedules(day_of_week)',
    );
    await db.execute('CREATE INDEX idx_sessions_course ON sessions(course_id)');
    await db.execute(
      'CREATE INDEX idx_logs_session ON attendance_logs(session_id)',
    );
  }

  Future<void> close() => raw.close();
}
