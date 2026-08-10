import 'dart:async';

import 'package:just_audio/just_audio.dart';

class RecordingPlayerController {
  final AudioPlayer _player = AudioPlayer();
  String? _currentId;
  StreamSubscription<PlayerState>? _stateSub;
  String? _lastError;

  String? get currentId => _currentId;

  String? get lastError => _lastError;

  bool get playing => _player.playing;

  Duration get position => _player.position;

  Duration get duration => _player.duration ?? Duration.zero;

  Stream<PlayerState> get playerStateStream => _player.playerStateStream;

  Stream<Duration> get positionStream => _player.positionStream;

  final List<void Function()> _listeners = [];
  StreamSubscription<Duration>? _posSub;

  void addListener(void Function() fn) => _listeners.add(fn);

  void removeListener(void Function() fn) => _listeners.remove(fn);

  RecordingPlayerController() {
    _stateSub = _player.playerStateStream.listen((_) => _notify());
    _posSub = _player.positionStream.listen((_) => _notify());
  }

  void _notify() {
    for (final fn in List.of(_listeners)) {
      fn();
    }
  }

  Future<void> play(String id, String filePath) async {
    try {
      if (_currentId == id) {
        await _player.play();
        return;
      }
      await _player.setAudioSource(AudioSource.file(filePath));
      _currentId = id;
      _lastError = null;
      await _player.play();
    } on Exception {
      _currentId = null;
      _lastError = 'Could not play this recording.';
      _notify();
    }
  }

  Future<void> toggle() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> pause() async {
    await _player.pause();
  }

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> stop() async {
    await _player.stop();
    _currentId = null;
    _notify();
  }

  Future<void> dispose() async {
    await _posSub?.cancel();
    await _stateSub?.cancel();
    await _player.dispose();
  }
}

final RecordingPlayerController recordingPlayer = RecordingPlayerController();
