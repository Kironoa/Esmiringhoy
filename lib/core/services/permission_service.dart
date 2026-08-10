import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  PermissionService._();
  static final PermissionService instance = PermissionService._();

  Future<bool> _request(Permission p, String purpose) async {
    final status = await p.status;
    if (status.isGranted) return true;
    final result = await p.request();
    if (result.isGranted) return true;
    if (result.isPermanentlyDenied) {
      await openAppSettings();
    }
    return false;
  }

  Future<bool> camera() => _request(Permission.camera, 'camera');

  Future<bool> photos() => _request(Permission.photos, 'photo library');

  Future<bool> microphone() => _request(Permission.microphone, 'microphone');

  Future<bool> notifications() =>
      _request(Permission.notification, 'notifications');
}
