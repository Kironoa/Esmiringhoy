import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/data_bus.dart';
import '../../core/services/photo_picker_service.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/memory.dart';
import '../../data/models/note.dart';
import '../../data/models/plan.dart';
import '../../data/repositories/memory_repository.dart';
import '../../data/repositories/note_repository.dart';
import '../../data/repositories/plan_repository.dart';
import '../../shared/widgets/common_widgets.dart';

class NoteEditScreen extends StatefulWidget {
  final String? noteId;
  final String? planId;
  final String? memoryId;

  const NoteEditScreen({super.key, this.noteId, this.planId, this.memoryId});

  @override
  State<NoteEditScreen> createState() => _NoteEditScreenState();
}

class _NoteEditScreenState extends State<NoteEditScreen> {
  final _repo = NoteRepository();
  final _planRepo = PlanRepository();
  final _memoryRepo = MemoryRepository();

  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  bool _isPinned = false;
  int _colorIndex = 0;
  String? _planId;
  String? _memoryId;
  List<NoteImage> _images = [];
  List<Plan> _plans = [];
  List<Memory> _memories = [];
  Note? _existing;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _planId = widget.planId;
    _memoryId = widget.memoryId;
    if (widget.noteId != null) {
      final note = await _repo.getById(widget.noteId!);
      if (note != null) {
        _existing = note;
        _titleController.text = note.title;
        _contentController.text = note.content;
        _isPinned = note.isPinned;
        _colorIndex = note.colorIndex;
        _planId = note.planId;
        _memoryId = note.memoryId;
        _images = await _repo.imagesFor(note.id);
      }
    }
    final results = await Future.wait([
      _planRepo.getAll(),
      _memoryRepo.getAll(),
    ]);
    if (!mounted) return;
    _plans = results[0] as List<Plan>;
    _memories = results[1] as List<Memory>;
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _addImage() async {
    final paths = await PhotoPickerService.instance.pickPhotos();
    if (paths.isEmpty || !mounted) return;
    for (final path in paths) {
      setState(() {
        _images.add(
          NoteImage(
            id: _uid(),
            noteId: _existing?.id ?? 'pending',
            path: path,
            sortOrder: _images.length,
          ),
        );
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final isNew = _existing == null;
      final note =
          _existing ??
          Note(
            id: const Uuid().v4(),
            title: '',
            content: '',
            createdAt: now,
            updatedAt: now,
          );
      final updated = Note(
        id: note.id,
        title: _titleController.text.trim(),
        content: _contentController.text,
        isPinned: _isPinned,
        colorIndex: _colorIndex,
        planId: _planId,
        memoryId: _memoryId,
        createdAt: note.createdAt,
        updatedAt: now,
      );
      if (isNew) {
        await _repo.insert(updated);
      } else {
        await _repo.update(updated);
      }
      for (final image in _images) {
        if (image.noteId != updated.id) {
          final fresh = NoteImage(
            id: image.id,
            noteId: updated.id,
            path: image.path,
            sortOrder: image.sortOrder,
          );
          await _repo.addImage(fresh);
        }
      }
      if (!mounted) return;
      context.read<DataBus>().bump();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Note saved')));
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the note.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_loading) {
      return Scaffold(appBar: AppBar(), body: const AppLoadingState());
    }
    final color =
        AppConstants.noteColors[_colorIndex % AppConstants.noteColors.length];
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? color.withValues(alpha: 0.12)
          : color,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(_existing == null ? 'New Note' : 'Edit Note'),
        actions: [
          IconButton(
            icon: Icon(_isPinned ? Icons.push_pin : Icons.push_pin_outlined),
            color: _isPinned ? scheme.primary : null,
            tooltip: 'Pin note',
            onPressed: () => setState(() => _isPinned = !_isPinned),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 80),
          children: [
            TextField(
              controller: _titleController,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              decoration: const InputDecoration(
                hintText: 'Title',
                border: InputBorder.none,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _contentController,
              maxLines: null,
              minLines: 8,
              decoration: const InputDecoration(
                hintText: 'Write something\u2026',
                border: InputBorder.none,
              ),
            ),
            const SizedBox(height: 8),
            if (_images.isNotEmpty)
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (final image in _images)
                    Stack(
                      children: [
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(
                              File(image.path),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: InkWell(
                            onTap: () async {
                              if (_existing != null) {
                                await _repo.removeImage(image.id);
                              }
                              setState(() => _images.remove(image));
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              padding: const EdgeInsets.all(3),
                              child: const Icon(
                                Icons.close,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _addImage,
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
              label: const Text('Add images'),
            ),
            const Divider(height: 28),
            Text(
              'Note color',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: [
                for (var i = 0; i < AppConstants.noteColors.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _colorIndex = i),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppConstants.noteColors[i],
                        shape: BoxShape.circle,
                        border: _colorIndex == i
                            ? Border.all(color: scheme.primary, width: 3)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(height: 28),
            Text(
              'Attach to',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (_plans.isNotEmpty)
              DropdownButtonFormField<String?>(
                initialValue: _planId,
                decoration: const InputDecoration(labelText: 'Plan (optional)'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('No plan'),
                  ),
                  for (final p in _plans)
                    DropdownMenuItem<String?>(
                      value: p.id,
                      child: Text(p.title),
                    ),
                ],
                onChanged: (v) => setState(() => _planId = v),
              ),
            if (_memories.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: _memoryId,
                decoration: const InputDecoration(
                  labelText: 'Memory (optional)',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('No memory'),
                  ),
                  for (final m in _memories)
                    DropdownMenuItem<String?>(
                      value: m.id,
                      child: Text(m.title),
                    ),
                ],
                onChanged: (v) => setState(() => _memoryId = v),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              _existing == null
                  ? 'Created now'
                  : 'Created ${Fmt.date(_existing!.createdAt)} \u00b7 Updated ${Fmt.date(_existing!.updatedAt)}',
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: const Text('Save Note'),
          ),
        ),
      ),
    );
  }

  String _uid() => 'img_${DateTime.now().microsecondsSinceEpoch}';
}
