import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/data_bus.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/note.dart';
import '../../data/repositories/note_repository.dart';
import '../../shared/widgets/common_widgets.dart';
import 'note_edit_screen.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _repo = NoteRepository();
  List<Note> _notes = [];
  bool _loading = true;
  String? _error;
  String _query = '';
  bool _pinnedOnly = false;

  late final DataBus _bus;

  @override
  void initState() {
    super.initState();
    _bus = context.read<DataBus>();
    _bus.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _bus.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final notes = await _repo.getAll();
      if (mounted) {
        setState(() {
          _notes = notes;
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load notes.';
        });
      }
    }
  }

  List<Note> get _visible {
    var list = _notes;
    if (_pinnedOnly) list = list.where((n) => n.isPinned).toList();
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list
          .where(
            (n) =>
                n.title.toLowerCase().contains(q) ||
                n.content.toLowerCase().contains(q),
          )
          .toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notes'),
        actions: [
          IconButton(
            icon: Icon(_pinnedOnly ? Icons.push_pin : Icons.push_pin_outlined),
            color: _pinnedOnly ? Theme.of(context).colorScheme.primary : null,
            tooltip: 'Pinned only',
            onPressed: () => setState(() => _pinnedOnly = !_pinnedOnly),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search notes',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() => _query = ''),
                      ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const AppLoadingState()
                : _error != null
                ? AppErrorState(message: _error!, onRetry: _load)
                : _visible.isEmpty
                ? const AppEmptyState(
                    icon: Icons.sticky_note_2_outlined,
                    title: 'No notes yet',
                    subtitle:
                        'Write down the little things you want to remember.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
                    itemCount: _visible.length,
                    itemBuilder: (context, i) => _noteCard(_visible[i]),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_notes',
        onPressed: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const NoteEditScreen())),
        icon: const Icon(Icons.add),
        label: const Text('New Note'),
      ),
    );
  }

  Widget _noteCard(Note note) {
    final scheme = Theme.of(context).colorScheme;
    final color = AppConstants
        .noteColors[note.colorIndex % AppConstants.noteColors.length];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        color: isDark ? color.withValues(alpha: 0.16) : color,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openNote(note),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        note.title.isEmpty ? 'Untitled note' : note.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (note.isPinned) ...[
                      Icon(Icons.push_pin, size: 16, color: scheme.primary),
                      const SizedBox(width: 4),
                    ],
                    PopupMenuButton<String>(
                      onSelected: (v) => _menu(note, v),
                      iconSize: 20,
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'pin',
                          child: Text(note.isPinned ? 'Unpin' : 'Pin'),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ),
                if (note.content.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    note.content,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, height: 1.4),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Updated ${Fmt.dateShort(note.updatedAt)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _menu(Note note, String v) async {
    if (v == 'pin') {
      await _repo.setPinned(note.id, !note.isPinned);
      await _load();
    } else if (v == 'delete') {
      await _repo.delete(note);
      if (!mounted) return;
      context.read<DataBus>().bump();
      await _load();
    }
  }

  void _openNote(Note note) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => NoteEditScreen(noteId: note.id)));
  }
}
