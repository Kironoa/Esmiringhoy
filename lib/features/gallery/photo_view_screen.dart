import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/data_bus.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/photo.dart';
import '../../data/repositories/gallery_repository.dart';

class PhotoViewerScreen extends StatefulWidget {
  final List<String> photos;
  final int initialIndex;
  final Photo? photo;

  const PhotoViewerScreen({
    super.key,
    required this.photos,
    required this.initialIndex,
    this.photo,
  });

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  final _repo = GalleryRepository();
  late PageController _controller;
  late int _index;
  bool _detailsVisible = true;

  Photo? get _currentPhoto => widget.photo ?? _findPhoto(widget.photos[_index]);

  Photo? _findPhoto(String path) {
    var found = _photoCache[path];
    if (found != null) return found;
    return null;
  }

  final Map<String, Photo> _photoCache = {};

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _controller = PageController(initialPage: _index);
    _preload();
  }

  Future<void> _preload() async {
    final photos = await _repo.allPhotos();
    for (final p in photos) {
      _photoCache[p.path] = p;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _editCaption() async {
    final photo = _currentPhoto;
    if (photo == null) return;
    final controller = TextEditingController(text: photo.caption ?? '');
    final caption = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Caption'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'A moment to remember\u2026',
          ),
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
    if (caption == null || !mounted) return;
    final updated = Photo(
      id: photo.id,
      path: photo.path,
      caption: caption.isEmpty ? null : caption,
      takenAt: photo.takenAt,
      albumId: photo.albumId,
      planId: photo.planId,
      memoryId: photo.memoryId,
      createdAt: photo.createdAt,
    );
    await _repo.updatePhoto(updated);
    if (!mounted) return;
    context.read<DataBus>().bump();
    setState(() {});
  }

  Future<void> _deletePhoto() async {
    final photo = _currentPhoto;
    if (photo == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete photo?'),
        content: const Text('This photo will be permanently removed.'),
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
    await _repo.deletePhoto(photo);
    if (!mounted) return;
    context.read<DataBus>().bump();
    if (widget.photos.length <= 1) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      widget.photos.removeAt(_index);
      if (_index >= widget.photos.length) _index = widget.photos.length - 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final photo = _currentPhoto;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.photos.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: Image.file(
                  File(widget.photos[i]),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white54,
                    size: 60,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: GestureDetector(
              onTap: () => setState(() => _detailsVisible = !_detailsVisible),
              child: AnimatedOpacity(
                opacity: _detailsVisible ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Expanded(
                          child: Text(
                            '${_index + 1} of ${widget.photos.length}',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: Colors.white,
                          ),
                          tooltip: 'Edit caption',
                          onPressed: _editCaption,
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.white,
                          ),
                          tooltip: 'Delete',
                          onPressed: _deletePhoto,
                        ),
                      ],
                    ),
                    if (photo != null && _detailsVisible) ...[
                      if (photo.caption != null && photo.caption!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            photo.caption!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      if (photo.takenAt != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            Fmt.date(photo.takenAt!),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
