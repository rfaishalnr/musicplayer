import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../core/accent.dart';
import '../core/audio_handler.dart';
import '../core/library.dart';
import 'equalizer_screen.dart';
import 'library_views.dart';
import 'visualizer_view.dart';

class FullPlayerScreen extends StatelessWidget {
  const FullPlayerScreen({super.key});

  static const _base = Color(0xFF0E0F12);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Color>(
      valueListenable: accentColor,
      builder: (context, accent, _) {
        // Tema gelap dipaksa di sini agar teks dan ikon selalu terlihat.
        final theme = ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: Colors.transparent,
          colorScheme: ColorScheme.fromSeed(
            seedColor: accent,
            brightness: Brightness.dark,
          ),
        );
        return Theme(
          data: theme,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.center,
                colors: [accent.withValues(alpha: 0.35), _base],
              ),
            ),
            child: Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.equalizer),
                    tooltip: 'Equalizer',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const EqualizerScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              body: ValueListenableBuilder<Track?>(
                valueListenable: audioHandler.currentTrack,
                builder: (context, track, _) {
                  if (track == null) {
                    return const Center(child: Text('Belum ada lagu diputar'));
                  }
                  return SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        children: [
                          Expanded(
                            flex: 6,
                            child: Center(child: _Artwork(track: track)),
                          ),
                          const SizedBox(height: 20),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            child: Column(
                              key: ValueKey(track.path),
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      Theme.of(context).textTheme.titleLarge,
                                ),
                                ArtistText(
                                  track: track,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: Colors.white60),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 72,
                            child: StreamBuilder<int?>(
                              stream: audioHandler
                                  .player.androidAudioSessionIdStream,
                              builder: (_, s) {
                                final id = s.data;
                                if (id == null) return const SizedBox();
                                return VisualizerView(
                                  sessionId: id,
                                  color: accent,
                                );
                              },
                            ),
                          ),
                          _SeekBar(accent: accent),
                          const SizedBox(height: 8),
                          _Controls(accent: accent),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size =
            box.maxWidth < box.maxHeight ? box.maxWidth : box.maxHeight;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: ScaleTransition(
              scale: Tween(begin: 0.96, end: 1.0).animate(anim),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey(track.path),
            child: TrackArt(track: track, size: size, radius: 16),
          ),
        );
      },
    );
  }
}

class _SeekBar extends StatelessWidget {
  const _SeekBar({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    final player = audioHandler.player;
    return StreamBuilder<Duration?>(
      stream: player.durationStream,
      builder: (_, dSnap) {
        final total = dSnap.data ?? Duration.zero;
        return StreamBuilder<Duration>(
          stream: player.positionStream,
          builder: (_, pSnap) {
            final pos = pSnap.data ?? Duration.zero;
            final max = total.inMilliseconds > 0
                ? total.inMilliseconds.toDouble()
                : 1.0;
            final value = pos.inMilliseconds.toDouble().clamp(0.0, max);
            return Column(
              children: [
                Slider(
                  value: value,
                  max: max,
                  activeColor: accent,
                  onChanged: (v) =>
                      audioHandler.seek(Duration(milliseconds: v.toInt())),
                ),
                Row(
                  children: [
                    Text(
                      formatDuration(pos),
                      style: const TextStyle(color: Colors.white60),
                    ),
                    const Spacer(),
                    Text(
                      formatDuration(total),
                      style: const TextStyle(color: Colors.white60),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    final player = audioHandler.player;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        StreamBuilder<bool>(
          stream: player.shuffleModeEnabledStream,
          builder: (_, s) {
            final on = s.data ?? false;
            return IconButton(
              icon: Icon(Icons.shuffle, color: on ? accent : Colors.white54),
              onPressed: () => audioHandler.setShuffle(!on),
            );
          },
        ),
        IconButton(
          iconSize: 36,
          icon: const Icon(Icons.skip_previous_rounded),
          onPressed: audioHandler.skipToPrevious,
        ),
        StreamBuilder<PlaybackState>(
          stream: audioHandler.playbackState,
          builder: (_, s) {
            final playing = s.data?.playing ?? false;
            return IconButton.filled(
              iconSize: 40,
              style: IconButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.black87,
              ),
              onPressed: playing ? audioHandler.pause : audioHandler.play,
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  key: ValueKey(playing),
                ),
              ),
            );
          },
        ),
        IconButton(
          iconSize: 36,
          icon: const Icon(Icons.skip_next_rounded),
          onPressed: audioHandler.skipToNext,
        ),
        StreamBuilder<LoopMode>(
          stream: player.loopModeStream,
          builder: (_, s) {
            final mode = s.data ?? LoopMode.off;
            return IconButton(
              icon: Icon(
                mode == LoopMode.one ? Icons.repeat_one : Icons.repeat,
                color: mode == LoopMode.off ? Colors.white54 : accent,
              ),
              onPressed: audioHandler.cycleLoop,
            );
          },
        ),
      ],
    );
  }
}