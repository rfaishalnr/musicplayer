import 'dart:collection';
import 'dart:io';

import 'package:on_audio_query/on_audio_query.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';

class Track {
  Track({
    required this.path,
    required this.title,
    this.artist,
    this.album,
    this.durationMs = 0,
    this.mediaId,
    this.dateAdded = 0,
  });

  final String path;
  final String title;
  final String? artist;
  final String? album;
  final int durationMs;
  final int? mediaId;
  final int dateAdded;

  String get folder => p.dirname(path);
}

enum SortMode { title, artist, album, duration, dateAdded }

extension SortModeLabel on SortMode {
  String get label => switch (this) {
        SortMode.title => 'Judul',
        SortMode.artist => 'Artis',
        SortMode.album => 'Album',
        SortMode.duration => 'Durasi',
        SortMode.dateAdded => 'Tanggal ditambahkan',
      };
}

const _audioExt = {
  '.mp3', '.m4a', '.aac', '.flac', '.wav', '.ogg', '.opus', '.amr',
};

class Library {
  final _query = OnAudioQuery();

  Future<bool> requestPermission() async {
    final audio = await Permission.audio.request();
    final storage = await Permission.storage.request();
    if (!audio.isGranted && !storage.isGranted) return false;
    // Untuk membaca semua folder, termasuk kartu SD. Di Android 11 ke atas
    // ini membuka halaman pengaturan, aktifkan "Izinkan akses ke semua file".
    if (!await Permission.manageExternalStorage.isGranted) {
      await Permission.manageExternalStorage.request();
    }
    return true;
  }

  /// Menggabungkan MediaStore dan penelusuran file, lalu membuang
  /// rekaman suara dan file di bawah 30 detik.
  Future<List<Track>> scan({void Function(String status)? onStatus}) async {
    final rows = <String, SongModel>{};
    try {
      final songs =
          await _query.querySongs(uriType: UriType.EXTERNAL, ignoreCase: true);
      for (final s in songs) {
        rows[s.data] = s;
      }
    } catch (_) {}

    final paths = <String>{...rows.keys};
    var found = 0;
    try {
      await for (final root in Directory('/storage').list(followLinks: false)) {
        if (root is! Directory || p.basename(root.path) == 'self') continue;
        await _walk(root, (path) {
          paths.add(path);
          found++;
          if (found % 100 == 0) onStatus?.call('Memindai folder... $found file');
        });
      }
    } catch (_) {}

    final tracks = <Track>[];
    for (final path in paths) {
      final s = rows[path];
      final raw = s?.title ?? '';
      final name = cleanTitle(raw.isEmpty ? p.basenameWithoutExtension(path) : raw);
      final duration = s?.duration ?? 0;
      if (duration > 0 && duration < 30000) continue;
      if (_isVoiceNote(path, name)) continue;
      tracks.add(Track(
        path: path,
        title: name,
        artist: _clean(s?.artist),
        album: _clean(s?.album),
        durationMs: duration,
        mediaId: s?.id,
        dateAdded: s?.dateAdded ?? 0,
      ));
    }
    return tracks;
  }

  Future<void> _walk(Directory dir, void Function(String path) onFile) async {
    try {
      await for (final entity in dir.list(followLinks: false)) {
        final name = p.basename(entity.path);
        if (name.startsWith('.')) continue;
        if (entity is Directory) {
          if (name == 'Android') continue;
          await _walk(entity, onFile);
        } else if (entity is File &&
            _audioExt.contains(p.extension(entity.path).toLowerCase())) {
          onFile(entity.path);
        }
      }
    } catch (_) {}
  }
}

String? _clean(String? v) {
  if (v == null) return null;
  final t = v.trim();
  if (t.isEmpty || t.toLowerCase() == '<unknown>') return null;
  return t;
}

bool _isVoiceNote(String path, String name) {
  final dir = p.dirname(path).toLowerCase();
  const folderHints = ['voice', 'recorder', 'rekaman', 'recording'];
  if (folderHints.any((h) => dir.contains(h))) return true;
  final file = p.basenameWithoutExtension(path).toLowerCase();
  return file.startsWith('ptt-') ||
      file.startsWith('voice') ||
      RegExp(r'^rec[\s_\-0-9]').hasMatch(file);
}

List<Track> sortTracks(List<Track> list, SortMode mode, bool ascending) {
  final out = [...list]..sort((a, b) {
      final r = switch (mode) {
        SortMode.title =>
          a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        SortMode.artist => (a.artist ?? '')
            .toLowerCase()
            .compareTo((b.artist ?? '').toLowerCase()),
        SortMode.album => (a.album ?? '')
            .toLowerCase()
            .compareTo((b.album ?? '').toLowerCase()),
        SortMode.duration => a.durationMs.compareTo(b.durationMs),
        SortMode.dateAdded => a.dateAdded.compareTo(b.dateAdded),
      };
      return ascending ? r : -r;
    });
  return out;
}

/// Kelompok diurutkan alfabetis (tanpa memperhatikan huruf besar kecil).
Map<String, List<Track>> groupTracks(
  List<Track> tracks,
  String Function(Track) keyOf,
) {
  final map = SplayTreeMap<String, List<Track>>(
    (a, b) => a.toLowerCase().compareTo(b.toLowerCase()),
  );
  for (final t in tracks) {
    map.putIfAbsent(keyOf(t), () => []).add(t);
  }
  return map;
}

/// Akar penyimpanan: /storage/emulated/0 atau /storage/XXXX-XXXX (kartu SD).
String? storageRootOf(String path) {
  final parts = p.split(path);
  if (parts.length < 3 || parts[1] != 'storage') return null;
  final depth = parts[2] == 'emulated' ? 4 : 3;
  if (parts.length < depth) return null;
  return p.joinAll(parts.sublist(0, depth));
}

/// Subfolder langsung dari [dir]. Jika [dir] null, daftarnya akar penyimpanan.
List<String> childFolders(String? dir, List<Track> tracks) {
  final out = <String>{};
  for (final t in tracks) {
    if (dir == null) {
      final root = storageRootOf(t.path);
      if (root != null) out.add(root);
      continue;
    }
    if (!p.isWithin(dir, t.folder)) continue;
    final rel = p.relative(t.folder, from: dir);
    out.add(p.join(dir, p.split(rel).first));
  }
  return out.toList()..sort();
}

List<Track> tracksIn(String dir, List<Track> tracks) =>
    tracks.where((t) => t.folder == dir).toList();

List<Track> songsUnder(String dir, List<Track> tracks) => tracks
    .where((t) => t.folder == dir || p.isWithin(dir, t.folder))
    .toList();

String formatDuration(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

String formatMs(int ms) => ms <= 0
    ? ''
    : formatDuration(Duration(milliseconds: ms));

String cleanTitle(String raw) {
  return raw.replaceFirst(RegExp(r'-[0-9a-fA-F]{6,}$'), '').trim();
}