import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'library.dart';
import 'store.dart';

import 'artwork.dart';

late MusicHandler audioHandler;

class MusicHandler extends BaseAudioHandler with SeekHandler {
  MusicHandler._(this.player, this.equalizer, this.loudness) {
    player.playbackEventStream.listen((_) => _broadcast());
    player.playerStateStream.listen((_) => _broadcast());
    player.currentIndexStream.listen(_onIndexChanged);
  }

  factory MusicHandler() {
    final equalizer = AndroidEqualizer();
    final loudness = AndroidLoudnessEnhancer();
    final player = AudioPlayer(
      audioPipeline: AudioPipeline(androidAudioEffects: [loudness, equalizer]),
    );
    return MusicHandler._(player, equalizer, loudness);
  }

  final AudioPlayer player;
  final AndroidEqualizer equalizer;
  final AndroidLoudnessEnhancer loudness;
  final ValueNotifier<Track?> currentTrack = ValueNotifier(null);
  List<Track> _tracks = [];

  // ----- Pemutaran -----

  Future<void> playTracks(List<Track> tracks, int startIndex) async {
    if (tracks.isEmpty) return;
    _tracks = tracks;
    queue.add(tracks.map(_toItem).toList());
    await player.setAudioSources(
      [for (final t in tracks) AudioSource.file(t.path, tag: _toItem(t))],
      initialIndex: startIndex,
    );
    await play();
  }

  Future<void> setShuffle(bool on) => player.setShuffleModeEnabled(on);

  Future<void> cycleLoop() {
    final next = switch (player.loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    return player.setLoopMode(next);
  }

  // ----- Equalizer -----

  Future<void> setEqEnabled(bool on) async {
    await equalizer.setEnabled(on);
    await loudness.setEnabled(on);
  }

  Future<void> setLoudness(double db) => loudness.setTargetGain(db);

  Future<void> setBassBoost(double amount) async {
    final p = await equalizer.parameters;
    final db = (amount * p.maxDecibels * 0.8)
        .clamp(p.minDecibels, p.maxDecibels)
        .toDouble();
    for (final band in p.bands.take(2)) {
      await band.setGain(db);
    }
  }

  Future<void> applyPreset(List<double> dbs) async {
    final p = await equalizer.parameters;
    final n = p.bands.length;
    for (var i = 0; i < n; i++) {
      final src = (i * dbs.length / n).floor().clamp(0, dbs.length - 1);
      final db = dbs[src].clamp(p.minDecibels, p.maxDecibels).toDouble();
      await p.bands[i].setGain(db);
    }
  }

  // ----- Kontrol dari notifikasi dan UI -----

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() => player.seekToNext();

  @override
  Future<void> skipToPrevious() => player.seekToPrevious();

  @override
  Future<void> stop() async {
    await player.stop();
    currentTrack.value = null;
    await super.stop();
  }

  // ----- Sinkronisasi state -----

  void _onIndexChanged(int? index) {
    if (index == null || index < 0 || index >= _tracks.length) return;
    final t = _tracks[index];
    currentTrack.value = t;
    mediaItem.add(_toItem(t));
    Store.addRecent(t.path);
    Artwork.onPlay(t);
  }

  void _broadcast() {
    final playing = player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        processingState: _processing(player.processingState),
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: player.currentIndex,
      ),
    );
  }

  AudioProcessingState _processing(ProcessingState s) => switch (s) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      };

  MediaItem _toItem(Track t) => MediaItem(
        id: t.path,
        title: t.title,
        artist: t.artist ?? '',
        album: t.album,
        duration: t.durationMs > 0 ? Duration(milliseconds: t.durationMs) : null,
      );
}