import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'cover_notice.dart';
import 'library.dart';

class ArtResult {
  const ArtResult(this.bytes, this.artist);
  final Uint8List? bytes;
  final String? artist;
}

class Artwork {
  Artwork._();

  /// Naik setiap kali cover atau artis baru selesai diunduh.
  static final updated = ValueNotifier<int>(0);

  static final _query = OnAudioQuery();
  static final _memory = <String, Future<ArtResult>>{};
  static final _results = <String, ArtResult>{};
  static final _online = <String, Future<void>>{};
  static final _queue = _Limiter(2);
  static Directory? _dir;

  /// Dipakai saat item tampil di layar. Hanya cache dan MediaStore, tanpa internet.
  static Future<ArtResult> cached(Track t) => _memory.putIfAbsent(
        t.path,
        () => _queue.run(() async {
          final r = await _local(t);
          _results[t.path] = r;
          return r;
        }),
      );

  /// Hasil yang sudah ada di memori, untuk menghindari kedipan saat rebuild.
  static ArtResult? peek(Track t) => _results[t.path];

  /// Dipanggil saat lagu mulai diputar. Jika cover atau artis belum ada,
  /// cari di internet dan tampilkan notifikasi progres.
  static void onPlay(Track t) {
    if (_online.containsKey(t.path)) return;
    _online[t.path] = _queue.run(() => _complete(t));
  }

  static Future<ArtResult> _local(Track t) async {
    try {
      final dir = await _cacheDir();
      final key = _stableKey(t.path);
      final coverFile = File(p.join(dir.path, '$key.jpg'));
      final artistFile = File(p.join(dir.path, '$key.txt'));

      Uint8List? bytes =
          coverFile.existsSync() ? await coverFile.readAsBytes() : null;
      String? artist = t.artist;
      if (artist == null && artistFile.existsSync()) {
        final saved = (await artistFile.readAsString()).trim();
        artist = saved.isEmpty ? null : saved;
      }

      if (bytes == null && t.mediaId != null) {
        bytes = await _fromMediaStore(t.mediaId!);
        if (bytes != null) await coverFile.writeAsBytes(bytes);
      }
      return ArtResult(bytes, artist);
    } catch (_) {
      return const ArtResult(null, null);
    }
  }

  static Future<void> _complete(Track t) async {
    try {
      final dir = await _cacheDir();
      final key = _stableKey(t.path);
      final coverFile = File(p.join(dir.path, '$key.jpg'));
      final artistFile = File(p.join(dir.path, '$key.txt'));

      final local = await _local(t);
      var bytes = local.bytes;
      var artist = local.artist;
      if (bytes != null && artist != null) return;

      await CoverNotice.begin(t.title);
      var ok = false;
      try {
        final online = await _fromItunes(
          t,
          wantArt: bytes == null,
          wantArtist: artist == null,
        );
        if (online != null) {
          final found = online.artist;
          if (artist == null && found != null) {
            artist = found;
            await artistFile.writeAsString(found);
          }
          final img = online.bytes;
          if (bytes == null && img != null) {
            bytes = img;
            await coverFile.writeAsBytes(img);
          }
        }
        ok = bytes != null || artist != null;
      } finally {
        await CoverNotice.end(t.title, ok: ok);
      }

      final result = ArtResult(bytes, artist);
      _results[t.path] = result;
      _memory[t.path] = Future.value(result);
      updated.value++;
    } catch (_) {}
  }

  static Future<Uint8List?> _fromMediaStore(int id) async {
    try {
      return await _query.queryArtwork(
        id,
        ArtworkType.AUDIO,
        size: 300,
        quality: 85,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<ArtResult?> _fromItunes(
    Track t, {
    required bool wantArt,
    required bool wantArtist,
  }) async {
    try {
      final term = t.artist == null ? t.title : '${t.artist} ${t.title}';
      final uri = Uri.https('itunes.apple.com', '/search', {
        'term': term,
        'entity': 'song',
        'limit': '1',
      });
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;

      final list = (jsonDecode(res.body)['results'] as List?) ?? const [];
      if (list.isEmpty) return null;
      final r = list.first as Map<String, dynamic>;

      final found = ((r['trackName'] as String?) ?? '').toLowerCase();
      final wanted = t.title.toLowerCase();
      if (found.isEmpty ||
          (!found.contains(wanted) && !wanted.contains(found))) {
        return null;
      }

      Uint8List? bytes;
      final art = r['artworkUrl100'] as String?;
      if (wantArt && art != null) {
        final img = await http
            .get(Uri.parse(art.replaceFirst('100x100bb', '300x300bb')))
            .timeout(const Duration(seconds: 8));
        if (img.statusCode == 200) bytes = img.bodyBytes;
      }
      return ArtResult(
        bytes,
        wantArtist ? r['artistName'] as String? : null,
      );
    } catch (_) {
      return null;
    }
  }

  /// Hash FNV-1a. String.hashCode tidak stabil antar-run.
  static String _stableKey(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16);
  }

  static Future<Directory> _cacheDir() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationSupportDirectory();
    final d = Directory(p.join(base.path, 'covers'));
    await d.create(recursive: true);
    return _dir = d;
  }
}

class _Limiter {
  _Limiter(this.max);
  final int max;
  int _running = 0;
  final _waiting = <Completer<void>>[];

  Future<T> run<T>(Future<T> Function() task) async {
    if (_running >= max) {
      final c = Completer<void>();
      _waiting.add(c);
      await c.future;
    }
    _running++;
    try {
      return await task();
    } finally {
      _running--;
      if (_waiting.isNotEmpty) _waiting.removeAt(0).complete();
    }
  }
}