import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../core/services/file_storage.dart';
import '../database/app_database.dart';
import '../models/memory.dart';

class MemoryRepository {
  final AppDatabase _appDb;
  Database? _overrideDb;

  MemoryRepository([AppDatabase? appDb])
    : _appDb = appDb ?? AppDatabase.instance;

  Future<Database> get _db async => _overrideDb ?? await _appDb.database;

  void useDb(Database db) => _overrideDb = db;

  Future<List<Memory>> getAll() async {
    final db = await _db;
    final rows = await db.query('memories', orderBy: 'date DESC');
    return rows.map(Memory.fromMap).toList();
  }

  Future<Memory?> getById(String id) async {
    final db = await _db;
    final rows = await db.query('memories', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Memory.fromMap(rows.first);
  }

  Future<List<Memory>> search(String query) async {
    final db = await _db;
    final rows = await db.query(
      'memories',
      where: 'title LIKE ? OR description LIKE ? OR location LIKE ?',
      whereArgs: ['%$query%', '%$query%', '%$query%'],
      orderBy: 'date DESC',
    );
    return rows.map(Memory.fromMap).toList();
  }

  Future<int> count() async {
    final db = await _db;
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM memories');
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<Memory> insert(Memory memory) async {
    final db = await _db;
    await db.insert('memories', memory.toMap());
    return memory;
  }

  Future<void> update(Memory memory) async {
    final db = await _db;
    await db.update(
      'memories',
      memory.toMap(),
      where: 'id = ?',
      whereArgs: [memory.id],
    );
  }

  Future<void> delete(Memory memory) async {
    final db = await _db;
    await FileStorage.instance.deleteIfExists(memory.coverPhoto);
    await db.delete('memories', where: 'id = ?', whereArgs: [memory.id]);
  }

  Future<Memory> fromPlan({
    required String planId,
    required String title,
    required DateTime date,
    String? description,
    String? location,
    String? coverPhoto,
  }) async {
    final db = await _db;
    return db.transaction((txn) async {
      final id = const Uuid().v4();
      final now = DateTime.now();
      await txn.insert('memories', {
        'id': id,
        'title': title,
        'date': date.millisecondsSinceEpoch,
        'description': description,
        'cover_photo': coverPhoto,
        'location': location,
        'plan_id': planId,
        'created_at': now.millisecondsSinceEpoch,
      });
      await txn.update(
        'photos',
        {'memory_id': id},
        where: 'plan_id = ?',
        whereArgs: [planId],
      );
      await txn.update(
        'notes',
        {'memory_id': id},
        where: 'plan_id = ?',
        whereArgs: [planId],
      );
      await txn.update(
        'audio_recordings',
        {'memory_id': id},
        where: 'plan_id = ?',
        whereArgs: [planId],
      );
      return Memory(
        id: id,
        title: title,
        date: date,
        description: description,
        coverPhoto: coverPhoto,
        location: location,
        planId: planId,
        createdAt: now,
      );
    });
  }
}
