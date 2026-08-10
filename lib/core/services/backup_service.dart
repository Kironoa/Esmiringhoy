import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../data/database/app_database.dart';
import 'file_storage.dart';

class BackupService {
  BackupService._();
  static final BackupService instance = BackupService._();

  static const _manifestName = 'our_plans_backup.json';

  Future<String> exportBackup() async {
    final db = await AppDatabase.instance.database;
    final tables = <String>[
      'plans',
      'schedule_items',
      'checklist_items',
      'expenses',
      'notes',
      'note_images',
      'albums',
      'photos',
      'audio_recordings',
      'memories',
    ];

    final dir = await FileStorage.instance.dir('backups');

    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final backupDir = Directory(p.join(dir.path, 'backup_$stamp'));
    if (await backupDir.exists()) {
      await backupDir.delete(recursive: true);
    }
    await backupDir.create(recursive: true);
    final mediaDir = Directory(p.join(backupDir.path, 'media'));
    await mediaDir.create(recursive: true);

    final data = <String, List<Map<String, Object?>>>{};
    final pathColumns = <String, List<String>>{
      'plans': ['cover_image'],
      'expenses': ['receipt_image'],
      'note_images': ['path'],
      'photos': ['path'],
      'audio_recordings': ['path'],
    };
    final pathRename = <String, String>{};

    for (final table in tables) {
      final rows = await db.query(table);
      final copy = <Map<String, Object?>>[];
      for (final row in rows) {
        final m = Map<String, Object?>.from(row);
        for (final col in pathColumns[table] ?? const <String>[]) {
          final val = m[col] as String?;
          if (val != null && val.isNotEmpty) {
            final src = File(val);
            if (await src.exists()) {
              final name = p.basename(val);
              final dest = File(p.join(mediaDir.path, name));
              if (!await dest.exists()) {
                await src.copy(dest.path);
              }
              m[col] = 'media/$name';
              pathRename[val] = 'media/$name';
            }
          }
        }
        copy.add(m);
      }
      data[table] = copy;
    }

    final manifest = jsonEncode({
      'app': 'Our Plans',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'data': data,
    });
    final manifestFile = File(p.join(backupDir.path, _manifestName));
    await manifestFile.writeAsString(manifest, flush: true);

    return backupDir.path;
  }

  Future<Map<String, String>> importBackup(String backupDirPath) async {
    final backupDir = Directory(backupDirPath);
    final manifestFile = File(p.join(backupDir.path, _manifestName));
    if (!await manifestFile.exists()) {
      throw const FileSystemException('No backup manifest found in folder.');
    }
    final manifest =
        jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>;
    final data = (manifest['data'] as Map<String, dynamic>? ?? {}).map(
      (k, v) => MapEntry(k, (v as List).cast<Map<String, Object?>>()),
    );

    final db = await AppDatabase.instance.database;
    final tables = <String>[
      'memories',
      'audio_recordings',
      'photos',
      'albums',
      'note_images',
      'notes',
      'expenses',
      'checklist_items',
      'schedule_items',
      'plans',
    ];
    await db.transaction((txn) async {
      for (final table in tables) {
        await txn.delete(table);
      }
      final photoDir = await FileStorage.instance.dir('photos');
      final audioDir = await FileStorage.instance.dir('audio');
      for (final entry in data.entries) {
        final table = entry.key;
        final rows = entry.value;
        for (var i = 0; i < rows.length; i++) {
          final m = Map<String, Object?>.from(rows[i]);
          for (final col in ['cover_image', 'receipt_image', 'path']) {
            final val = m[col] as String?;
            if (val != null && val.startsWith('media/')) {
              final src = File(p.join(backupDir.path, val));
              if (!await src.exists()) continue;
              final targetDir = table == 'audio_recordings'
                  ? audioDir
                  : photoDir;
              final targetName = FileStorage.uniqueName(
                'restored_$i',
                p.extension(val),
              );
              final target = File(p.join(targetDir.path, targetName));
              await src.copy(target.path);
              m[col] = target.path;
            }
          }
          await txn.insert(table, m);
        }
      }
    });
    return {'imported_tables': '${data.length}'};
  }

  Future<List<File>> listBackups() async {
    final dir = await FileStorage.instance.dir('backups');
    final entries = dir.listSync().whereType<Directory>().toList();
    final result = <File>[];
    for (final d in entries) {
      final m = File(p.join(d.path, _manifestName));
      if (await m.exists()) result.add(m);
    }
    return result;
  }

  Future<int> deleteBackup(String backupDirPath) async {
    final d = Directory(backupDirPath);
    if (await d.exists()) {
      await d.delete(recursive: true);
    }
    return 0;
  }
}
