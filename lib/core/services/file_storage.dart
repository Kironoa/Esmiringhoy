import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class FileStorage {
  FileStorage._();
  static final FileStorage instance = FileStorage._();

  Directory? _root;

  Future<Directory> _rootDir() async {
    if (_root != null) return _root!;
    final base = await getApplicationDocumentsDirectory();
    _root = Directory(p.join(base.path, 'our_plans'));
    if (!await _root!.exists()) await _root!.create(recursive: true);
    return _root!;
  }

  Future<Directory> dir(String folder) async {
    final d = Directory(p.join((await _rootDir()).path, folder));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<String> saveBytes(
    String folder,
    String fileName,
    Uint8List bytes,
  ) async {
    final d = await dir(folder);
    final file = File(p.join(d.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<String> copyInto(
    String folder,
    String sourcePath, {
    String? fileName,
  }) async {
    final d = await dir(folder);
    final name = fileName ?? p.basename(sourcePath);
    final target = File(p.join(d.path, name));
    await target.parent.create(recursive: true);
    await File(sourcePath).copy(target.path);
    return target.path;
  }

  Future<String> copyBytesInto(
    String folder,
    String fileName,
    List<int> bytes,
  ) async {
    final d = await dir(folder);
    final target = File(p.join(d.path, fileName));
    await target.writeAsBytes(bytes, flush: true);
    return target.path;
  }

  Future<void> deleteIfExists(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  Future<bool> exists(String path) async {
    try {
      return await File(path).exists();
    } catch (_) {
      return false;
    }
  }

  Future<void> deleteFolder(String folder) async {
    final d = await dir(folder);
    try {
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
  }

  static String uniqueName(String base, String ext) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final rand = ts.toString();
    return '${base}_$rand.$ext';
  }

  String pathIn(String folder, String name) {
    return '${_root?.path ?? ''}/$folder/$name';
  }
}
