import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/services/audio_recorder_service.dart';
import '../../core/services/data_bus.dart';
import '../../core/services/permission_service.dart';
import '../../core/services/photo_picker_service.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/audio_recording.dart';
import '../../data/models/expense.dart';
import '../../data/models/memory.dart';
import '../../data/models/note.dart';
import '../../data/models/photo.dart';
import '../../data/models/plan.dart';
import '../../data/repositories/audio_repository.dart';
import '../../data/repositories/expense_repository.dart';
import '../../data/repositories/gallery_repository.dart';
import '../../data/repositories/memory_repository.dart';
import '../../data/repositories/note_repository.dart';
import '../../data/repositories/plan_repository.dart';
import '../../shared/widgets/audio_tile.dart';
import '../../shared/widgets/common_widgets.dart';
import '../expenses/expense_editor.dart';
import '../gallery/photo_view_screen.dart';
import '../notes/note_edit_screen.dart';

class MemoryDetailScreen extends StatefulWidget {
  final String memoryId;

  const MemoryDetailScreen({super.key, required this.memoryId});

  @override
  State<MemoryDetailScreen> createState() => _MemoryDetailScreenState();
}

class _MemoryDetailScreenState extends State<MemoryDetailScreen> {
  final _memoryRepo = MemoryRepository();
  final _galleryRepo = GalleryRepository();
  final _audioRepo = AudioRepository();
  final _noteRepo = NoteRepository();
  final _expenseRepo = ExpenseRepository();
  final _planRepo = PlanRepository();

  Memory? _memory;
  List<Photo> _photos = [];
  List<AudioRecording> _recordings = [];
  List<Note> _notes = [];
  List<Expense> _expenses = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final memory = await _memoryRepo.getById(widget.memoryId);
      if (memory == null) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'This memory no longer exists.';
          });
        }
        return;
      }
      final planId = memory.planId;
      final results = await Future.wait([
        _galleryRepo.photosForMemory(memory.id),
        _audioRepo.forMemory(memory.id),
        _noteRepo.forMemory(memory.id),
        planId == null
            ? Future.value(<Plan>[])
            : _planRepo.getById(planId).then((p) => p == null ? <Plan>[] : [p]),
        planId == null
            ? Future.value(<Expense>[])
            : _expenseRepo.getAll(planId: planId),
      ]);
      // Also include photos/notes/recordings still linked to the plan
      final planPhotos = planId == null
          ? <Photo>[]
          : await _galleryRepo.photosForPlan(planId);
      final planNotes = planId == null
          ? <Note>[]
          : await _noteRepo.forPlan(planId);
      final planAudio = planId == null
          ? <AudioRecording>[]
          : await _audioRepo.forPlan(planId);
      if (!mounted) return;
      setState(() {
        _memory = memory;
        _photos = _mergePhotos((results[0] as List<Photo>) + planPhotos);
        _recordings = _mergeAudio(
          (results[1] as List<AudioRecording>) + planAudio,
        );
        _notes = _mergeNotes((results[2] as List<Note>) + planNotes);
        _expenses = results[4] as List<Expense>;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load this memory.';
        });
      }
    }
  }

  List<Photo> _mergePhotos(List<Photo> photos) {
    final seen = <String>{};
    return photos.where((p) => seen.add(p.id)).toList();
  }

  List<AudioRecording> _mergeAudio(List<AudioRecording> audio) {
    final seen = <String>{};
    return audio.where((a) => seen.add(a.id)).toList();
  }

  List<Note> _mergeNotes(List<Note> notes) {
    final seen = <String>{};
    return notes.where((n) => seen.add(n.id)).toList();
  }

  Future<void> _addPhotos() async {
    final paths = await PhotoPickerService.instance.pickPhotos();
    for (final path in paths) {
      await _galleryRepo.addPhoto(
        Photo(
          id: const Uuid().v4(),
          path: path,
          memoryId: widget.memoryId,
          takenAt: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      );
    }
    if (paths.isNotEmpty) {
      if (!mounted) return;
      context.read<DataBus>().bump();
      await _load();
    }
  }

  Future<void> _addNote() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NoteEditScreen(memoryId: widget.memoryId),
      ),
    );
    await _load();
  }

  Future<void> _addRecording() async {
    final ok = await PermissionService.instance.microphone();
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Microphone permission is needed to record.'),
          ),
        );
      }
      return;
    }
    final started = await AudioRecorderService.instance.start();
    if (!started) return;
    if (!mounted) return;
    final session = await showModalBottomSheet<RecordingSession>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (ctx) => _MemoryRecorderSheet(
        onStop: () async {
          final session = await AudioRecorderService.instance.stop();
          if (ctx.mounted) Navigator.pop(ctx, session);
        },
      ),
    );
    if (session == null || !mounted) return;
    await _audioRepo.insert(
      AudioRecording(
        id: const Uuid().v4(),
        title: 'Memory voice ${Fmt.dateShort(DateTime.now())}',
        path: session.path,
        durationMs: session.duration.inMilliseconds,
        memoryId: widget.memoryId,
        createdAt: DateTime.now(),
      ),
    );
    if (!mounted) return;
    context.read<DataBus>().bump();
    await _load();
  }

  Future<void> _addExpense() async {
    await showExpenseEditor(context, planId: _memory?.planId);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(appBar: AppBar(), body: const AppLoadingState());
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(),
        body: AppErrorState(message: _error!, onRetry: _load),
      );
    }
    final memory = _memory!;
    final spent = _expenses.fold(0.0, (s, e) => s + e.amount);
    return Scaffold(
      appBar: AppBar(title: const Text('Memory')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
        children: [
          if (memory.coverPhoto != null)
            CoverImage(
              path: memory.coverPhoto,
              width: double.infinity,
              height: 190,
              radius: 20,
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.favorite, color: Color(0xFFD64550), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  memory.title,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _metaRow(Icons.calendar_month_outlined, Fmt.date(memory.date)),
          if (memory.location != null && memory.location!.isNotEmpty)
            _metaRow(Icons.place_outlined, memory.location!),
          if (memory.description != null && memory.description!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                memory.description!,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 20),
          Row(
            children: [
              _countChip(
                Icons.photo_library_outlined,
                '${_photos.length} photos',
              ),
              const SizedBox(width: 10),
              _countChip(Icons.mic_outlined, '${_recordings.length} voice'),
              const SizedBox(width: 10),
              _countChip(
                Icons.sticky_note_2_outlined,
                '${_notes.length} notes',
              ),
            ],
          ),
          const SizedBox(height: 12),
          _countChip(Icons.receipt_long_outlined, '${Fmt.money(spent)} spent'),
          _photoBadgeSection(),
          _audioSection(),
          _notesSection(),
          _expensesSection(spent),
        ],
      ),
    );
  }

  Widget _countChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFFD64550)),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 11.5)),
        ],
      ),
    );
  }

  Widget _metaRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 7),
          Text(text, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }

  Widget _photoBadgeSection() {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Photos',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _addPhotos,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_photos.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: Text('No photos in this memory yet.')),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
              ),
              itemCount: _photos.length,
              itemBuilder: (context, i) {
                final photo = _photos[i];
                return GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PhotoViewerScreen(
                        photos: _photos.map((p) => p.path).toList(),
                        initialIndex: i,
                      ),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(photo.path),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        child: const Icon(Icons.broken_image_outlined),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _audioSection() {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Voice messages',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _addRecording,
                icon: const Icon(Icons.mic, size: 18),
                label: const Text('Record'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_recordings.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: Text('No voice messages yet.')),
              ),
            )
          else
            for (final r in _recordings)
              AudioTile(
                id: r.id,
                title: r.title,
                filePath: r.path,
                duration: Duration(milliseconds: r.durationMs),
              ),
        ],
      ),
    );
  }

  Widget _notesSection() {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Notes',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _addNote,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_notes.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: Text('No notes in this memory yet.')),
              ),
            )
          else
            for (final note in _notes)
              Card(
                child: ListTile(
                  title: Text(
                    note.title.isEmpty ? 'Untitled note' : note.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    note.content,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => NoteEditScreen(noteId: note.id),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _expensesSection(double spent) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Expenses',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _addExpense,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_expenses.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: Text('No expenses for this memory.')),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (final e in _expenses.take(5))
                    ListTile(
                      dense: true,
                      title: Text(
                        e.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(e.category),
                      trailing: Text(
                        Fmt.money(e.amount),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MemoryRecorderSheet extends StatelessWidget {
  final Future<void> Function() onStop;

  const _MemoryRecorderSheet({required this.onStop});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.mic, size: 48, color: Color(0xFFD64550)),
            const SizedBox(height: 12),
            const Text(
              'Recording\u2026',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
            const SizedBox(height: 20),
            IconButton.filled(
              iconSize: 34,
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              icon: const Icon(Icons.stop),
              onPressed: onStop,
            ),
          ],
        ),
      ),
    );
  }
}
