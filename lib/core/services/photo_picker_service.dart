import 'package:image_picker/image_picker.dart';

import 'file_storage.dart';
import 'permission_service.dart';

class PhotoPickerService {
  PhotoPickerService._();
  static final PhotoPickerService instance = PhotoPickerService._();

  final ImagePicker _picker = ImagePicker();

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
}
