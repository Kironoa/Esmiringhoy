import 'package:sqflite/sqflite.dart';

import '../../core/services/file_storage.dart';
import '../database/app_database.dart';
import '../models/photo.dart';

class GalleryRepository {
  final AppDatabase _appDb;
  Database? _overrideDb;

  GalleryRepository([AppDatabase? appDb])
    : _appDb = appDb ?? AppDatabase.instance;

  Future<Database> get _db async => _overrideDb ?? await _appDb.database;

  void useDb(Database db) => _overrideDb = db;

  Future<List<Album>> albums() async {
    final db = await _db;
    final rows = await db.query('albums', orderBy: 'created_at DESC');
    return rows.map(Album.fromMap).toList();
  }

  Future<Album> createAlbum(String name) async {
    final now = DateTime.now();
    final album = Album(id: _id(), name: name, createdAt: now);
    final db = await _db;
    await db.insert('albums', album.toMap());
    return album;
  }

  Future<void> renameAlbum(String id, String name) async {
    final db = await _db;
    await db.update('albums', {'name': name}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteAlbum(String id) async {
    final db = await _db;
    final photos = await photosInAlbum(id);
    for (final p in photos) {
      await deletePhoto(p);
    }
    await db.delete('albums', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Photo>> allPhotos() async {
    final db = await _db;
    final rows = await db.query('photos', orderBy: 'created_at DESC');
    return rows.map(Photo.fromMap).toList();
  }

  Future<List<Photo>> photosInAlbum(String albumId) async {
    final db = await _db;
    final rows = await db.query(
      'photos',
      where: 'album_id = ?',
      whereArgs: [albumId],
      orderBy: 'created_at DESC',
    );
    return rows.map(Photo.fromMap).toList();
  }

  Future<List<Photo>> photosForPlan(String planId) async {
    final db = await _db;
    final rows = await db.query(
      'photos',
      where: 'plan_id = ?',
      whereArgs: [planId],
      orderBy: 'created_at DESC',
    );
    return rows.map(Photo.fromMap).toList();
  }

  Future<List<Photo>> photosForMemory(String memoryId) async {
    final db = await _db;
    final rows = await db.query(
      'photos',
      where: 'memory_id = ?',
      whereArgs: [memoryId],
      orderBy: 'created_at DESC',
    );
    return rows.map(Photo.fromMap).toList();
  }

  Future<int> photoCount() async {
    final db = await _db;
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM photos');
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<List<Photo>> search(String query) async {
    final db = await _db;
    final rows = await db.query(
      'photos',
      where: 'caption LIKE ?',
      whereArgs: ['%$query%'],
      orderBy: 'created_at DESC',
    );
    return rows.map(Photo.fromMap).toList();
  }

  Future<Photo> addPhoto(Photo photo) async {
    final db = await _db;
    await db.insert('photos', photo.toMap());
    return photo;
  }

  Future<void> updatePhoto(Photo photo) async {
    final db = await _db;
    await db.update(
      'photos',
      photo.toMap(),
      where: 'id = ?',
      whereArgs: [photo.id],
    );
  }

  Future<void> deletePhoto(Photo photo) async {
    final db = await _db;
    await FileStorage.instance.deleteIfExists(photo.path);
    await db.delete('photos', where: 'id = ?', whereArgs: [photo.id]);
  }

  static String _id() =>
      'album_${DateTime.now().millisecondsSinceEpoch}_${DateTime.now().microsecond}';
}
