import 'dart:io';

import 'package:image_picker/image_picker.dart';

import 'file_storage.dart';
import 'permission_service.dart';

class PickedMedia {
  final String path;
  final bool isVideo;

  PickedMedia({required this.path, required this.isVideo});
}

class PhotoPickerService {
  PhotoPickerService._();
  static final PhotoPickerService instance = PhotoPickerService._();

  final ImagePicker _picker = ImagePicker();

  static const List<String> _videoExtensions = [
    '.mp4',
    '.mov',
    '.avi',
    '.mkv',
    '.webm',
    '.3gp',
    '.m4v',
    '.wmv',
    '.flv',
    '.mpeg',
    '.mpg',
  ];

  static bool isVideoFile(String path) {
    final ext = path.split('.').last.toLowerCase();
    return _videoExtensions.contains('.$ext');
  }

  Future<String?> takePhoto() async {
    if (!await PermissionService.instance.camera()) return null;
    try {
      final shot = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 90,
      );
      if (shot == null) return null;
      return FileStorage.instance.copyInto(
        'photos',
        shot.path,
        fileName: FileStorage.uniqueName('camera', 'jpg'),
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<String>> pickPhotos({bool multi = true}) async {
    try {
      final List<XFile> picked;
      if (multi) {
        picked = await _picker.pickMultiImage(imageQuality: 90);
      } else {
        final single = await _picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 90,
        );
        picked = single == null ? [] : [single];
      }
      final saved = <String>[];
      for (final f in picked) {
        final ext = f.path.split('.').last.toLowerCase();
        final name = FileStorage.uniqueName(
          'photo',
          ext.length <= 4 ? ext : 'jpg',
        );
        saved.add(
          await FileStorage.instance.copyInto('photos', f.path, fileName: name),
        );
      }
      return saved;
    } catch (_) {
      return [];
    }
  }

  Future<List<PickedMedia>> pickMedia({bool multi = true}) async {
    try {
      final List<XFile> picked;
      if (multi && (Platform.isAndroid || Platform.isIOS)) {
        picked = await _picker.pickMultipleMedia();
      } else {
        final single = await _picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 90,
        );
        picked = single == null ? [] : [single];
      }
      final saved = <PickedMedia>[];
      for (final f in picked) {
        final isVideo = f.mimeType?.startsWith('video/') == true ||
            isVideoFile(f.path);
        final ext = isVideo
            ? (f.path.split('.').last.length <= 4
                  ? f.path.split('.').last.toLowerCase()
                  : 'mp4')
            : 'jpg';
        final name = FileStorage.uniqueName(isVideo ? 'video' : 'photo', ext);
        saved.add(
          PickedMedia(
            path: await FileStorage.instance.copyInto(
              'photos',
              f.path,
              fileName: name,
            ),
            isVideo: isVideo,
          ),
        );
      }
      return saved;
    } catch (_) {
      return [];
    }
  }
}