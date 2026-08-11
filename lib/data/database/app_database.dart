import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    DatabaseFactory factory;
    String path;
    if (Platform.isAndroid || Platform.isIOS) {
      factory = databaseFactory;
      path = p.join(await getDatabasesPath(), 'our_plans.db');
    } else {
      sqfliteFfiInit();
      factory = databaseFactoryFfi;
      final dir = await getApplicationSupportDirectory();
      path = p.join(dir.path, 'our_plans.db');
    }
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) => _createSchema(db),
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              'ALTER TABLE photos ADD COLUMN is_video INTEGER NOT NULL DEFAULT 0',
            );
          }
        },
      ),
    );
  }

  Future<Database> openInMemory() async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) => _createSchema(db),
      ),
    );
    return db;
  }

  static Future<void> _createSchema(Database db) async {
    await db.execute('''
CREATE TABLE plans (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  cover_image TEXT,
  start_date INTEGER NOT NULL,
  end_date INTEGER,
  start_time TEXT,
  end_time TEXT,
  location TEXT,
  description TEXT,
  estimated_budget REAL NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'planned',
  is_archived INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
)''');
    await db.execute('''
CREATE TABLE schedule_items (
  id TEXT PRIMARY KEY,
  plan_id TEXT NOT NULL,
  time TEXT,
  title TEXT NOT NULL,
  description TEXT,
  sort_order INTEGER NOT NULL
)''');
    await db.execute('''
CREATE TABLE checklist_items (
  id TEXT PRIMARY KEY,
  plan_id TEXT NOT NULL,
  text TEXT NOT NULL,
  is_done INTEGER NOT NULL DEFAULT 0,
  sort_order INTEGER NOT NULL
)''');
    await db.execute('''
CREATE TABLE expenses (
  id TEXT PRIMARY KEY,
  description TEXT NOT NULL,
  amount REAL NOT NULL,
  category TEXT NOT NULL,
  date INTEGER NOT NULL,
  paid_by TEXT,
  note TEXT,
  receipt_image TEXT,
  plan_id TEXT
)''');
    await db.execute('''
CREATE TABLE notes (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  is_pinned INTEGER NOT NULL DEFAULT 0,
  color INTEGER NOT NULL DEFAULT 0,
  plan_id TEXT,
  memory_id TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
)''');
    await db.execute('''
CREATE TABLE note_images (
  id TEXT PRIMARY KEY,
  note_id TEXT NOT NULL,
  path TEXT NOT NULL,
  sort_order INTEGER NOT NULL
)''');
    await db.execute('''
CREATE TABLE albums (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  created_at INTEGER NOT NULL
)''');
    await db.execute('''
CREATE TABLE photos (
  id TEXT PRIMARY KEY,
  path TEXT NOT NULL,
  caption TEXT,
  taken_at INTEGER,
  album_id TEXT,
  plan_id TEXT,
  memory_id TEXT,
  is_video INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL
)''');
    await db.execute('''
CREATE TABLE audio_recordings (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  path TEXT NOT NULL,
  duration_ms INTEGER NOT NULL,
  plan_id TEXT,
  memory_id TEXT,
  created_at INTEGER NOT NULL
)''');
    await db.execute('''
CREATE TABLE memories (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  date INTEGER NOT NULL,
  description TEXT,
  cover_photo TEXT,
  location TEXT,
  plan_id TEXT,
  created_at INTEGER NOT NULL
)''');
    await db.execute(
      'CREATE INDEX idx_schedule_plan ON schedule_items(plan_id)',
    );
    await db.execute(
      'CREATE INDEX idx_checklist_plan ON checklist_items(plan_id)',
    );
    await db.execute('CREATE INDEX idx_expenses_plan ON expenses(plan_id)');
    await db.execute('CREATE INDEX idx_notes_plan ON notes(plan_id)');
    await db.execute('CREATE INDEX idx_notes_memory ON notes(memory_id)');
    await db.execute('CREATE INDEX idx_photos_album ON photos(album_id)');
    await db.execute('CREATE INDEX idx_photos_plan ON photos(plan_id)');
    await db.execute('CREATE INDEX idx_photos_memory ON photos(memory_id)');
    await db.execute(
      'CREATE INDEX idx_audio_plan ON audio_recordings(plan_id)',
    );
    await db.execute(
      'CREATE INDEX idx_audio_memory ON audio_recordings(memory_id)',
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
