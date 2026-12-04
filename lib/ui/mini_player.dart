import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import '../core/audio_handler.dart';
import '../core/library.dart';
import '../core/theme.dart';
import 'full_player.dart';
import 'library_views.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Track?>(
      valueListenable: audioHandler.currentTrack,
      builder: (context, track, _) {
        if (track == null) return const SizedBox.shrink();
        return Material(
          color: kSurfaceHigh,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StreamBuilder<Duration>(
                  stream: audioHandler.player.positionStream,
                  builder: (_, snap) {
                    final total = track.durationMs;
                    final pos = snap.data?.inMilliseconds ?? 0;
                    final value = total == 0
                        ? 0.0
                        : (pos / total).clamp(0.0, 1.0).toDouble();
                    return LinearProgressIndicator(
                      value: value,
                      minHeight: 2,
                      backgroundColor: Colors.white10,
                      color: kAccent,
                    );
                  },
                ),
                ListTile(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const FullPlayerScreen()),
                  ),
                  leading: TrackArt(track: track, size: 44, radius: 6),
                  title: Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: ArtistText(
                    track: track,
                    style: const TextStyle(color: kMuted),
                  ),
                  trailing: StreamBuilder<PlaybackState>(
                    stream: audioHandler.playbackState,
                    builder: (_, s) {
                      final playing = s.data?.playing ?? false;
                      return IconButton(
                        onPressed:
                            playing ? audioHandler.pause : audioHandler.play,
                        icon: Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: Colors.white,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}