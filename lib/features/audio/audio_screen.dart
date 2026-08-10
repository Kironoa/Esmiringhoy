import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/audio_recorder_service.dart';
import '../../core/services/data_bus.dart';
import '../../core/services/permission_service.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/audio_recording.dart';
import '../../data/repositories/audio_repository.dart';
import '../../shared/widgets/audio_tile.dart';
import '../../shared/widgets/common_widgets.dart';

class AudioScreen extends StatefulWidget {
  final bool openRecorder;

  const AudioScreen({super.key, this.openRecorder = false});

  @override
  State<AudioScreen> createState() => _AudioScreenState();
}

class _AudioScreenState extends State<AudioScreen> {
  final _repo = AudioRepository();
  final _recorder = AudioRecorderService.instance;

  List<AudioRecording> _recordings = [];
  bool _loading = true;
  String? _error;

  late final DataBus _bus;

  @override
  void initState() {
    super.initState();
    _bus = context.read<DataBus>();
    _bus.addListener(_load);
    _load();
    if (widget.openRecorder) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _beginRecording());
    }
  }

  @override
  void dispose() {
    _bus.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final recordings = await _repo.getAll();
      if (mounted) {
        setState(() {
          _recordings = recordings;
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load recordings.';
        });
      }
    }
  }

  Future<void> _beginRecording() async {
    final ok = await PermissionService.instance.microphone();
    if (!ok) {
      if (mounted) {
        _showPermissionDialog();
      }
      return;
    }
    if (!mounted) return;
    final started = await _recorder.start();
    if (!started) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not start recording.')),
        );
      }
      return;
    }
    if (!mounted) return;
    final session = await showModalBottomSheet<RecordingSession>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (ctx) => _RecorderSheet(
        onStop: () async {
          final session = await _recorder.stop();
          if (ctx.mounted) Navigator.pop(ctx, session);
        },
        onPause: () => _recorder.pause(),
        onResume: () => _recorder.resume(),
      ),
    );
    if (session == null || !mounted) return;
    await _saveRecording(session);
  }

  Future<void> _saveRecording(RecordingSession session) async {
    final title = await _promptTitle(
      initial: 'Voice message ${Fmt.dateShort(DateTime.now())}',
    );
    if (title == null || !mounted) {
      await _recorder.stop(discard: true);
      return;
    }
    final recording = AudioRecording(
      id: _uid(),
      title: title,
      path: session.path,
      durationMs: session.duration.inMilliseconds,
      createdAt: DateTime.now(),
    );
    await _repo.insert(recording);
    if (!mounted) return;
    context.read<DataBus>().bump();
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Recording saved \u2764')));
    }
  }

  Future<String?> _promptTitle({String? initial}) async {
    final controller = TextEditingController(text: initial ?? '');
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Name your recording'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _rename(AudioRecording r) async {
    final title = await _promptTitle(initial: r.title);
    if (title == null || title.isEmpty || !mounted) return;
    await _repo.update(
      AudioRecording(
        id: r.id,
        title: title,
        path: r.path,
        durationMs: r.durationMs,
        planId: r.planId,
        memoryId: r.memoryId,
        createdAt: r.createdAt,
      ),
    );
    await _load();
  }

  Future<void> _delete(AudioRecording r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete recording?'),
        content: Text('"${r.title}" will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _repo.delete(r);
    if (!mounted) return;
    context.read<DataBus>().bump();
    await _load();
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Microphone permission needed'),
        content: const Text(
          'Our Plans needs microphone access to record voice messages for each other. You can grant it in your device settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Voice Messages')),
      body: _loading
          ? const AppLoadingState()
          : _error != null
          ? AppErrorState(message: _error!, onRetry: _load)
          : _recordings.isEmpty
          ? const AppEmptyState(
              icon: Icons.mic_none,
              title: 'No voice messages yet',
              subtitle: 'Record a goodnight message or a little hello.',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
              itemCount: _recordings.length,
              itemBuilder: (context, i) {
                final r = _recordings[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AudioTile(
                    id: r.id,
                    title: r.title,
                    filePath: r.path,
                    duration: Duration(milliseconds: r.durationMs),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'rename') _rename(r);
                        if (v == 'delete') _delete(r);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'rename', child: Text('Rename')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_audio',
        onPressed: _beginRecording,
        icon: const Icon(Icons.mic),
        label: const Text('Record'),
      ),
    );
  }

  String _uid() => 'rec_${DateTime.now().microsecondsSinceEpoch}';
}

class _RecorderSheet extends StatefulWidget {
  final Future<void> Function() onStop;
  final Future<void> Function() onPause;
  final Future<void> Function() onResume;

  const _RecorderSheet({
    required this.onStop,
    required this.onPause,
    required this.onResume,
  });

  @override
  State<_RecorderSheet> createState() => _RecorderSheetState();
}

class _RecorderSheetState extends State<_RecorderSheet> {
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rec = AudioRecorderService.instance;
    final paused = rec.isPaused;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 20),
            Icon(
              paused ? Icons.pause_circle : Icons.mic,
              size: 48,
              color: const Color(0xFFD64550),
            ),
            const SizedBox(height: 12),
            Text(
              paused ? 'Paused' : 'Recording\u2026',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
            const SizedBox(height: 6),
            Text(
              Fmt.duration(_stopwatch.elapsed),
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  iconSize: 30,
                  icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                  onPressed: () async {
                    if (paused) {
                      await widget.onResume();
                    } else {
                      await widget.onPause();
                    }
                    if (mounted) setState(() {});
                  },
                ),
                const SizedBox(width: 24),
                IconButton.filled(
                  iconSize: 32,
                  style: IconButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
                  icon: const Icon(Icons.stop),
                  onPressed: widget.onStop,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Pause if you need a moment. Stop saves the recording.',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
