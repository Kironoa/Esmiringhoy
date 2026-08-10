import 'dart:io';

import 'package:record/record.dart';

import 'file_storage.dart';
import 'permission_service.dart';

class RecordingSession {
  final String path;
  final Duration duration;

  RecordingSession({required this.path, required this.duration});
}

class AudioRecorderService {
  AudioRecorderService._();
  static final AudioRecorderService instance = AudioRecorderService._();

  AudioRecorder? _recorder;
  String? _currentPath;
  DateTime? _startedAt;
  Duration _recordedBefore = Duration.zero;
  bool _paused = false;

  bool get isPaused => _paused;

  Future<bool> get isRecording async =>
      _recorder != null && await _recorder!.isRecording();

  static RecordConfig _config() {
    if (Platform.isAndroid || Platform.isIOS) {
      return const RecordConfig(encoder: AudioEncoder.aacLc);
    }
    return const RecordConfig(encoder: AudioEncoder.wav);
  }

  Future<bool> start() async {
    if (!await PermissionService.instance.microphone()) return false;
    try {
      _recorder ??= AudioRecorder();
      if (await _recorder!.isRecording()) return true;
      _currentPath ??= await _newPath();
      await _recorder!.start(_config(), path: _currentPath!);
      _startedAt = DateTime.now();
      _recordedBefore = Duration.zero;
      _paused = false;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> pause() async {
    try {
      _paused = true;
      await _recorder?.pause();
      if (_startedAt != null) {
        _recordedBefore += DateTime.now().difference(_startedAt!);
        _startedAt = null;
      }
    } catch (_) {}
  }

  Future<void> resume() async {
    try {
      _paused = false;
      await _recorder?.resume();
      _startedAt = DateTime.now();
    } catch (_) {}
  }

  Future<RecordingSession?> stop({bool discard = false}) async {
    final r = _recorder;
    if (r == null) return null;
    try {
      if (await r.isRecording()) {
        await r.stop();
      }
    } catch (_) {}
    _paused = false;
    final path = _currentPath;
    Duration total = _recordedBefore;
    if (_startedAt != null) {
      total += DateTime.now().difference(_startedAt!);
    }
    _recordedBefore = Duration.zero;
    _startedAt = null;
    _currentPath = null;
    if (discard || path == null) {
      if (path != null) {
        await FileStorage.instance.deleteIfExists(path);
      }
      return null;
    }
    if (total.inMilliseconds < 200) {
      await FileStorage.instance.deleteIfExists(path);
      return null;
    }
    return RecordingSession(path: path, duration: total);
  }

  Future<String> _newPath() async {
    final dir = await FileStorage.instance.dir('audio');
    final ext = Platform.isAndroid || Platform.isIOS ? 'm4a' : 'wav';
    final name = FileStorage.uniqueName('recording', ext);
    return '${dir.path}${Platform.pathSeparator}$name';
  }
}
