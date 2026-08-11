import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/services/photo_picker_service.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/photo.dart';
import '../../data/repositories/audio_repository.dart';
import '../../data/repositories/expense_repository.dart';
import '../../data/repositories/gallery_repository.dart';
import '../../data/repositories/global_search.dart';
import '../../data/repositories/memory_repository.dart';
import '../../data/repositories/note_repository.dart';
import '../../data/repositories/plan_repository.dart';
import '../audio/audio_screen.dart';
import '../expenses/expense_editor.dart';
import '../gallery/album_detail_screen.dart';
import '../gallery/photo_view_screen.dart';
import '../memories/memory_detail_screen.dart';
import '../notes/note_edit_screen.dart';
import '../plans/plan_detail_screen.dart';
import '../../shared/widgets/common_widgets.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _planRepo = PlanRepository();
  final _expenseRepo = ExpenseRepository();
  final _noteRepo = NoteRepository();
  final _galleryRepo = GalleryRepository();
  final _memoryRepo = MemoryRepository();
  final _audioRepo = AudioRepository();

  late final GlobalSearch _search = GlobalSearch(
    plans: _searchPlans,
    expenses: (q) async => (await _expenseRepo.search(q))
        .map(
          (e) => expenseResult(
            e.id,
            e.description,
            subtitle: '${Fmt.date(e.date)} \u2022 ${Fmt.money(e.amount)}',
          ),
        )
        .toList(),
    notes: (q) async => (await _noteRepo.search(q))
        .map(
          (n) => noteResult(
            n.id,
            n.title.isEmpty ? 'Untitled note' : n.title,
            subtitle: n.content,
          ),
        )
        .toList(),
    albums: _searchAlbums,
    photos: (q) async => (await _galleryRepo.search(q))
        .map(
          (p) => photoResult(
            p.id,
            'Photo',
            imagePath: p.path,
            subtitle: p.caption,
          ),
        )
        .toList(),
    memories: (q) async => (await _memoryRepo.search(q))
        .map(
          (m) => memoryResult(
            m.id,
            m.title,
            subtitle: Fmt.date(m.date),
            imagePath: m.coverPhoto,
          ),
        )
        .toList(),
    audio: (q) async => (await _audioRepo.search(q))
        .map(
          (a) => audioResult(
            a.id,
            a.title,
            subtitle: Fmt.duration(Duration(milliseconds: a.durationMs)),
          ),
        )
        .toList(),
  );

  Future<List<SearchResult>> _searchPlans(String q) async {
    final plans = await _planRepo.getAll();
    final query = q.toLowerCase();
    return plans
        .where(
          (p) =>
              p.title.toLowerCase().contains(query) ||
              (p.location?.toLowerCase().contains(query) ?? false) ||
              (p.description?.toLowerCase().contains(query) ?? false),
        )
        .map(
          (p) => planResult(
            p.id,
            p.title,
            subtitle: Fmt.dateRange(p.startDate, p.endDate),
            imagePath: p.coverImage,
          ),
        )
        .toList();
  }

  Future<List<SearchResult>> _searchAlbums(String q) async {
    final albums = await _galleryRepo.albums();
    final query = q.toLowerCase();
    final photos = await _galleryRepo.allPhotos();
    return albums.where((a) => a.name.toLowerCase().contains(query)).map((a) {
      Photo? cover;
      for (final p in photos) {
        if (p.albumId == a.id) {
          cover = p;
          break;
        }
      }
      return albumResult(
        a.id,
        a.name,
        subtitle: 'Album',
        imagePath: cover?.path,
      );
    }).toList();
  }

  String _query = '';
  List<SearchResult> _results = [];
  bool _searching = false;
  Set<String> _typeFilter = {};

  Future<void> _runSearch(String query) async {
    _query = query;
    if (query.trim().isEmpty) {
      setState(() {
        _results = [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    final results = await _search.search(query);
    if (!mounted) return;
    setState(() {
      _results = results;
      _searching = false;
    });
  }

  List<SearchResult> get _visible {
    if (_typeFilter.isEmpty) return _results;
    return _results.where((r) => _typeFilter.contains(r.type)).toList();
  }

  Set<String> get _types => _results.map((r) => r.type).toSet();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: TextField(
              autofocus: true,
              onChanged: _runSearch,
              decoration: InputDecoration(
                hintText: 'Search plans, notes, expenses\u2026',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _query = '';
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          if (_types.isNotEmpty)
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 6,
                ),
                children: [
                  FilterChip(
                    label: const Text('All'),
                    selected: _typeFilter.isEmpty,
                    onSelected: (_) => setState(() => _typeFilter = {}),
                  ),
                  for (final type in _types)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: FilterChip(
                        label: Text(type),
                        selected: _typeFilter.contains(type),
                        onSelected: (v) => setState(() {
                          if (v) {
                            _typeFilter.add(type);
                          } else {
                            _typeFilter.remove(type);
                          }
                        }),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: _query.isEmpty
                ? Center(
                    child: Text(
                      'Search across everything the two of you share',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : _searching
                ? const AppLoadingState()
                : _visible.isEmpty
                ? const Center(child: Text('Nothing found'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                    itemCount: _visible.length,
                    itemBuilder: (context, i) {
                      final r = _visible[i];
                      return _resultTile(r);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _resultTile(SearchResult r) {
    final icon = switch (r.type) {
      'Plan' => Icons.calendar_month_outlined,
      'Expense' => Icons.receipt_long_outlined,
      'Note' => Icons.sticky_note_2_outlined,
      'Album' => Icons.photo_library_outlined,
      'Photo' => Icons.image_outlined,
      'Memory' => Icons.favorite_outline,
      'Audio' => Icons.mic_outlined,
      _ => Icons.label_outline,
    };
    return ListTile(
      leading: r.imagePath != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(r.imagePath!),
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Icon(icon, color: Theme.of(context).colorScheme.primary),
              ),
            )
          : Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [r.type, if (r.subtitle != null) r.subtitle!].join(' \u2022 '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () => _open(r),
    );
  }

  void _open(SearchResult r) {
    switch (r.type) {
      case 'Plan':
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PlanDetailScreen(planId: r.id)),
        );
      case 'Expense':
        showExpenseEditor(context);
      case 'Note':
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => NoteEditScreen(noteId: r.id)));
      case 'Album':
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => AlbumDetailScreen(albumId: r.id)),
        );
      case 'Photo':
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PhotoViewerScreen(
              photos: [
                Photo(
                  id: 'search_${r.id}',
                  path: r.imagePath ?? '',
                  isVideo: r.imagePath != null &&
                      PhotoPickerService.isVideoFile(r.imagePath!),
                  createdAt: DateTime.now(),
                ),
              ],
              initialIndex: 0,
            ),
          ),
        );
      case 'Memory':
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => MemoryDetailScreen(memoryId: r.id)),
        );
      case 'Audio':
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const AudioScreen()));
    }
  }
}
