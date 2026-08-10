import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/services/data_bus.dart';
import '../../core/services/photo_picker_service.dart';
import '../../data/models/photo.dart';
import '../../data/repositories/gallery_repository.dart';
import '../../shared/widgets/common_widgets.dart';
import 'album_detail_screen.dart';
import 'photo_view_screen.dart';

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  final _repo = GalleryRepository();
  List<Album> _albums = [];
  List<Photo> _allPhotos = [];
  bool _loading = true;
  String? _error;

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
      final results = await Future.wait([_repo.albums(), _repo.allPhotos()]);
      if (mounted) {
        setState(() {
          _albums = results[0] as List<Album>;
          _allPhotos = results[1] as List<Photo>;
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load your gallery.';
        });
      }
    }
  }

  Future<void> _createAlbum() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New album'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Album name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    await _repo.createAlbum(name);
    if (!mounted) return;
    context.read<DataBus>().bump();
    await _load();
  }

  Future<void> _importToLibrary() async {
    final paths = await PhotoPickerService.instance.pickPhotos();
    for (final path in paths) {
      await _repo.addPhoto(
        Photo(
          id: const Uuid().v4(),
          path: path,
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

  Future<void> _takePhoto() async {
    final path = await PhotoPickerService.instance.takePhoto();
    if (path == null) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Camera permission needed'),
            content: const Text(
              'Our Plans needs camera access to take photos. You can grant it in your device settings.',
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
      return;
    }
    await _repo.addPhoto(
      Photo(
        id: const Uuid().v4(),
        path: path,
        takenAt: DateTime.now(),
        createdAt: DateTime.now(),
      ),
    );
    if (!mounted) return;
    context.read<DataBus>().bump();
    await _load();
  }

  List<Photo> _photosIn(Album album) =>
      _allPhotos.where((p) => p.albumId == album.id).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gallery'),
        actions: [
          IconButton(
            icon: const Icon(Icons.photo_camera_outlined),
            tooltip: 'Take a photo',
            onPressed: _takePhoto,
          ),
          IconButton(
            icon: const Icon(Icons.add_photo_alternate_outlined),
            tooltip: 'Import photos',
            onPressed: _importToLibrary,
          ),
        ],
      ),
      body: _loading
          ? const AppLoadingState()
          : _error != null
          ? AppErrorState(message: _error!, onRetry: _load)
          : _content(context),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_gallery',
        onPressed: _createAlbum,
        icon: const Icon(Icons.add),
        label: const Text('New Album'),
      ),
    );
  }

  Widget _content(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
      children: [
        if (_albums.isNotEmpty) ...[
          Text(
            'Albums',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.95,
            ),
            itemCount: _albums.length,
            itemBuilder: (context, i) => _albumCard(_albums[i]),
          ),
        ],
        if (_allPhotos.isNotEmpty) ...[
          if (_albums.isNotEmpty) const SizedBox(height: 18),
          Text(
            'All photos',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          _photoGrid(_allPhotos),
        ],
        if (_albums.isEmpty && _allPhotos.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 60),
            child: AppEmptyState(
              icon: Icons.photo_library_outlined,
              title: 'Your gallery is empty',
              subtitle:
                  'Import photos or create an album to start your scrapbook.',
            ),
          ),
      ],
    );
  }

  Widget _albumCard(Album album) {
    final photos = _photosIn(album);
    final cover = photos.isEmpty ? null : photos.first.path;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AlbumDetailScreen(albumId: album.id)),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Center(
                child: cover == null
                    ? const Icon(Icons.photo_library_outlined, size: 40)
                    : SizedBox.expand(
                        child: Image.file(
                          File(cover),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined, size: 40),
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${photos.length} photo${photos.length == 1 ? '' : 's'}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photoGrid(List<Photo> photos) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: photos.length,
      itemBuilder: (context, i) {
        final photo = photos[i];
        return GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PhotoViewerScreen(
                photos: photos.map((p) => p.path).toList(),
                initialIndex: i,
              ),
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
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
    );
  }
}
