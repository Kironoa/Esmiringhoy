import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/services/player_controller.dart';
import '../../core/utils/formatters.dart';

class AudioTile extends StatefulWidget {
  final String id;
  final String title;
  final String filePath;
  final Duration? duration;
  final Widget? trailing;
  final VoidCallback? onTap;

  const AudioTile({
    super.key,
    required this.id,
    required this.title,
    required this.filePath,
    this.duration,
    this.trailing,
    this.onTap,
  });

  @override
  State<AudioTile> createState() => _AudioTileState();
}

class _AudioTileState extends State<AudioTile> {
  double? _dragValue;

  bool get _isThis => recordingPlayer.currentId == widget.id;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<PlayerState>(
      stream: recordingPlayer.playerStateStream,
      builder: (context, playingSnap) {
        final isPlaying = _isThis && (playingSnap.data?.playing ?? false);
        return StreamBuilder<Duration>(
          stream: recordingPlayer.positionStream,
          initialData: Duration.zero,
          builder: (context, posSnap) {
            final position = _isThis
                ? posSnap.data ?? Duration.zero
                : Duration.zero;
            final total = _isThis ? recordingPlayer.duration : Duration.zero;
            final progress = total.inMilliseconds > 0
                ? (position.inMilliseconds / total.inMilliseconds).clamp(
                    0.0,
                    1.0,
                  )
                : 0.0;
            return Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Row(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(30),
                      onTap: () async {
                        if (_isThis && isPlaying) {
                          await recordingPlayer.pause();
                        } else {
                          await recordingPlayer.play(
                            widget.id,
                            widget.filePath,
                          );
                        }
                      },
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: scheme.primary,
                        ),
                        child: Icon(
                          isPlaying ? Icons.pause : Icons.play_arrow,
                          color: scheme.onPrimary,
                          size: 28,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (total.inMilliseconds > 0 && _isThis)
                            SliderTheme(
                              data: SliderThemeData(
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 7,
                                ),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 14,
                                ),
                              ),
                              child: Slider(
                                value: _dragValue ?? progress.toDouble(),
                                onChanged: (v) =>
                                    setState(() => _dragValue = v),
                                onChangeEnd: (v) {
                                  recordingPlayer.seek(
                                    Duration(
                                      milliseconds: (v * total.inMilliseconds)
                                          .round(),
                                    ),
                                  );
                                  setState(() => _dragValue = null);
                                },
                              ),
                            )
                          else
                            Text(
                              _isThis && total.inMilliseconds > 0
                                  ? '${Fmt.duration(position)} / ${Fmt.duration(total)}'
                                  : Fmt.duration(
                                      widget.duration ?? Duration.zero,
                                    ),
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    widget.trailing ?? const SizedBox.shrink(),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
