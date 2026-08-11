import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/data_bus.dart';
import '../../data/models/photo.dart';
import '../../data/repositories/gallery_repository.dart';
import '../../shared/widgets/common_widgets.dart';
import 'album_detail_screen.dart';
import 'media_thumb.dart';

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

  List<Photo> _photosIn(Album album) =>
      _allPhotos.where((p) => p.albumId == album.id).toList();

  String _mediaCount(List<Photo> photos) {
    final videos = photos.where((p) => p.isVideo).length;
    final pics = photos.length - videos;
    final parts = <String>[];
    if (pics > 0) parts.add('$pics photo${pics == 1 ? '' : 's'}');
    if (videos > 0) parts.add('$videos video${videos == 1 ? '' : 's'}');
    return parts.isEmpty ? 'Empty' : parts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gallery')),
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
        if (_albums.isEmpty && _allPhotos.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 60),
            child: AppEmptyState(
              icon: Icons.photo_library_outlined,
              title: 'Your gallery is empty',
              subtitle:
                  'Import photos or videos or create an album to start your scrapbook.',
            ),
          ),
      ],
    );
  }

  Widget _albumCard(Album album) {
    final photos = _photosIn(album);
    final cover = photos.isEmpty ? null : photos.first;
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
                        child: MediaThumb(
                          path: cover.path,
                          isVideo: cover.isVideo,
                          fallbackIcon: const Icon(
                            Icons.photo_library_outlined,
                            size: 40,
                          ),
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
                    _mediaCount(photos),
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
}
