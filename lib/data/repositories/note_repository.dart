import 'package:sqflite/sqflite.dart';

import '../../core/services/file_storage.dart';
import '../database/app_database.dart';
import '../models/note.dart';

class NoteRepository {
  final AppDatabase _appDb;
  Database? _overrideDb;

  NoteRepository([AppDatabase? appDb]) : _appDb = appDb ?? AppDatabase.instance;

  Future<Database> get _db async => _overrideDb ?? await _appDb.database;

  void useDb(Database db) => _overrideDb = db;

  Future<List<Note>> getAll() async {
    final db = await _db;
    final rows = await db.query(
      'notes',
      orderBy: 'is_pinned DESC, updated_at DESC',
    );
    return rows.map(Note.fromMap).toList();
  }

  Future<Note?> getById(String id) async {
    final db = await _db;
    final rows = await db.query('notes', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Note.fromMap(rows.first);
  }

  Future<List<Note>> forPlan(String planId) async {
    final db = await _db;
    final rows = await db.query(
      'notes',
      where: 'plan_id = ?',
      whereArgs: [planId],
      orderBy: 'updated_at DESC',
    );
    return rows.map(Note.fromMap).toList();
  }

  Future<List<Note>> forMemory(String memoryId) async {
    final db = await _db;
    final rows = await db.query(
      'notes',
      where: 'memory_id = ?',
      whereArgs: [memoryId],
      orderBy: 'updated_at DESC',
    );
    return rows.map(Note.fromMap).toList();
  }

  Future<List<Note>> search(String query) async {
    final db = await _db;
    final rows = await db.query(
      'notes',
      where: 'title LIKE ? OR content LIKE ?',
      whereArgs: ['%$query%', '%$query%'],
      orderBy: 'is_pinned DESC, updated_at DESC',
    );
    return rows.map(Note.fromMap).toList();
  }

  Future<int> count() async {
    final db = await _db;
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM notes');
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<Note> insert(Note note) async {
    final db = await _db;
    await db.insert('notes', note.toMap());
    return note;
  }

  Future<void> update(Note note) async {
    final db = await _db;
    await db.update(
      'notes',
      note.toMap(),
      where: 'id = ?',
      whereArgs: [note.id],
    );
  }

  Future<void> delete(Note note) async {
    final db = await _db;
    final images = await imagesFor(note.id);
    for (final img in images) {
      await FileStorage.instance.deleteIfExists(img.path);
    }
    await db.delete('note_images', where: 'note_id = ?', whereArgs: [note.id]);
    await db.delete('notes', where: 'id = ?', whereArgs: [note.id]);
  }

  Future<void> setPinned(String id, bool pinned) async {
    final db = await _db;
    await db.update(
      'notes',
      {
        'is_pinned': pinned ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<NoteImage>> imagesFor(String noteId) async {
    final db = await _db;
    final rows = await db.query(
      'note_images',
      where: 'note_id = ?',
      whereArgs: [noteId],
      orderBy: 'sort_order ASC',
    );
    return rows.map(NoteImage.fromMap).toList();
  }

  Future<NoteImage> addImage(NoteImage image) async {
    final db = await _db;
    await db.insert('note_images', image.toMap());
    return image;
  }

  Future<void> removeImage(String imageId) async {
    final db = await _db;
    final rows = await db.query(
      'note_images',
      where: 'id = ?',
      whereArgs: [imageId],
    );
    for (final r in rows) {
      await FileStorage.instance.deleteIfExists((NoteImage.fromMap(r)).path);
    }
    await db.delete('note_images', where: 'id = ?', whereArgs: [imageId]);
  }
}
