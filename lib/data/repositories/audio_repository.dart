import 'package:sqflite/sqflite.dart';

import '../../core/services/file_storage.dart';
import '../database/app_database.dart';
import '../models/audio_recording.dart';

class AudioRepository {
  final AppDatabase _appDb;
  Database? _overrideDb;

  AudioRepository([AppDatabase? appDb])
    : _appDb = appDb ?? AppDatabase.instance;

  Future<Database> get _db async => _overrideDb ?? await _appDb.database;

  void useDb(Database db) => _overrideDb = db;

  Future<List<AudioRecording>> getAll() async {
    final db = await _db;
    final rows = await db.query('audio_recordings', orderBy: 'created_at DESC');
    return rows.map(AudioRecording.fromMap).toList();
  }

  Future<List<AudioRecording>> forPlan(String planId) async {
    final db = await _db;
    final rows = await db.query(
      'audio_recordings',
      where: 'plan_id = ?',
      whereArgs: [planId],
      orderBy: 'created_at DESC',
    );
    return rows.map(AudioRecording.fromMap).toList();
  }

  Future<List<AudioRecording>> forMemory(String memoryId) async {
    final db = await _db;
    final rows = await db.query(
      'audio_recordings',
      where: 'memory_id = ?',
      whereArgs: [memoryId],
      orderBy: 'created_at DESC',
    );
    return rows.map(AudioRecording.fromMap).toList();
  }

  Future<int> count() async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM audio_recordings',
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<List<AudioRecording>> search(String query) async {
    final db = await _db;
    final rows = await db.query(
      'audio_recordings',
      where: 'title LIKE ?',
      whereArgs: ['%$query%'],
      orderBy: 'created_at DESC',
    );
    return rows.map(AudioRecording.fromMap).toList();
  }

  Future<AudioRecording> insert(AudioRecording r) async {
    final db = await _db;
    await db.insert('audio_recordings', r.toMap());
    return r;
  }

  Future<void> update(AudioRecording r) async {
    final db = await _db;
    await db.update(
      'audio_recordings',
      r.toMap(),
      where: 'id = ?',
      whereArgs: [r.id],
    );
  }

  Future<void> delete(AudioRecording r) async {
    final db = await _db;
    await FileStorage.instance.deleteIfExists(r.path);
    await db.delete('audio_recordings', where: 'id = ?', whereArgs: [r.id]);
  }
}
