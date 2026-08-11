import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:video_thumbnail/video_thumbnail.dart';

import 'file_storage.dart';

class VideoThumbnailService {
  VideoThumbnailService._();
  static final VideoThumbnailService instance = VideoThumbnailService._();

  final Map<String, String?> _cache = {};
  final Map<String, Future<String?>> _pending = {};

  Future<String?> thumbnailFor(String videoPath) async {
    if (_cache.containsKey(videoPath)) return _cache[videoPath];
    final existing = _pending[videoPath];
    if (existing != null) return existing;
    final future = _generate(videoPath);
    _pending[videoPath] = future;
    final result = await future;
    _pending.remove(videoPath);
    _cache[videoPath] = result;
    return result;
  }

  Future<String?> _generate(String videoPath) async {
    if (!Platform.isAndroid && !Platform.isIOS) return null;
    try {
      final base = p.basenameWithoutExtension(videoPath);
      final target = p.join(
        (await FileStorage.instance.dir('thumbnails')).path,
        '${base}_thumb.jpg',
      );
      if (await File(target).exists()) return target;
      final thumb = await VideoThumbnail.thumbnailFile(
        video: videoPath,
        thumbnailPath: target,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 512,
        quality: 85,
      );
      return thumb;
    } catch (_) {
      return null;
    }
  }

  void clear() => _cache.clear();
}