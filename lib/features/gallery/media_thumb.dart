import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/services/video_thumbnail_service.dart';

class MediaThumb extends StatelessWidget {
  final String path;
  final bool isVideo;
  final BoxFit fit;
  final Widget? fallbackIcon;

  const MediaThumb({
    super.key,
    required this.path,
    this.isVideo = false,
    this.fit = BoxFit.cover,
    this.fallbackIcon,
  });

  @override
  Widget build(BuildContext context) {
    if (!isVideo) {
      return Image.file(
        File(path),
        fit: fit,
        errorBuilder: (_, _, _) => _fallback(context),
      );
    }
    return FutureBuilder<String?>(
      future: VideoThumbnailService.instance.thumbnailFor(path),
      builder: (context, snap) {
        final thumb = snap.data;
        final child = thumb == null
            ? _fallback(context)
            : Image.file(
                File(thumb),
                fit: fit,
                errorBuilder: (_, _, _) => _fallback(context),
              );
        return Stack(
          fit: StackFit.expand,
          children: [
            child,
            Center(
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.black45,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _fallback(BuildContext context) {
    final icon = fallbackIcon ??
        Icon(
          isVideo
              ? Icons.movie_outlined
              : Icons.broken_image_outlined,
          size: 40,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );
    return Center(child: icon);
  }
}