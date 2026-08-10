import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/data_bus.dart';
import '../../core/services/photo_picker_service.dart';
import '../../data/models/photo.dart';
import '../../data/repositories/gallery_repository.dart';
import '../../shared/widgets/common_widgets.dart';
import 'photo_view_screen.dart';

class AlbumDetailScreen extends StatefulWidget {
  final String albumId;

  const AlbumDetailScreen({super.key, required this.albumId});

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen> {
  final _repo = GalleryRepository();
  Album? _album;
  List<Photo> _photos = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final albums = await _repo.albums();
      Album? album;
      for (final a in albums) {
        if (a.id == widget.albumId) {
          album = a;
          break;
        }
      }
      final photos = await _repo.photosInAlbum(widget.albumId);
      if (!mounted) return;
      setState(() {
        _album = album;
        _photos = photos;
        _loading = false;
        _error = album == null ? 'Album not found.' : null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load this album.';
        });
      }
    }
  }

  Future<void> _rename() async {
    final controller = TextEditingController(text: _album?.name ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename album'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    await _repo.renameAlbum(widget.albumId, name);
    if (!mounted) return;
    context.read<DataBus>().bump();
    await _load();
  }

  Future<void> _addPhotos() async {
    final paths = await PhotoPickerService.instance.pickPhotos();
    for (final path in paths) {
      final photo = _photos.where((p) => p.path == path).toList();
      if (photo.isNotEmpty) continue;
      await _repo.addPhoto(
        Photo(
          id: _uid(),
          path: path,
          albumId: widget.albumId,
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

  Future<void> _deleteAlbum() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete album?'),
        content: Text(
          '"${_album!.name}" and all photos inside it will be removed.',
        ),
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
    if (ok != true || !mounted) return;
    await _repo.deleteAlbum(widget.albumId);
    if (!mounted) return;
    context.read<DataBus>().bump();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(_album?.name ?? 'Album'),
        actions: [
          IconButton(
            icon: const Icon(Icons.drive_file_rename_outline),
            tooltip: 'Rename',
            onPressed: _rename,
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'delete') _deleteAlbum();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'delete', child: Text('Delete album')),
            ],
          ),
        ],
      ),
      body: _loading
          ? const AppLoadingState()
          : _error != null
          ? AppErrorState(message: _error!, onRetry: _load)
          : _photos.isEmpty
          ? const AppEmptyState(
              icon: Icons.add_photo_alternate_outlined,
              title: 'No photos in this album yet',
              subtitle: 'Add photos to start collecting memories.',
            )
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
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
                        photo: photo,
                      ),
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.file(
                      File(photo.path),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_album_detail',
        onPressed: _addPhotos,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('Add Photos'),
      ),
    );
  }

  String _uid() => 'ph_${DateTime.now().microsecondsSinceEpoch}';
}
