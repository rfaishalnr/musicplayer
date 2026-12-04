import 'dart:math';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../core/artwork.dart';
import '../core/audio_handler.dart';
import '../core/library.dart';
import '../core/store.dart';
import 'mini_player.dart';

/// Muncul pelan dan naik sedikit. Delay dibatasi agar scroll tetap cepat.
class FadeInItem extends StatelessWidget {
  const FadeInItem({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 220 + min(index, 8) * 40),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, (1 - v) * 10),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Sampul kotak. Ikut berubah saat cover baru selesai diunduh.
class TrackArt extends StatelessWidget {
  const TrackArt({
    super.key,
    required this.track,
    required this.size,
    this.radius = 8,
  });

  final Track track;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Artwork.updated,
      builder: (context, _, __) => FutureBuilder<ArtResult>(
        future: Artwork.cached(track),
        initialData: Artwork.peek(track),
        builder: (context, snap) {
          final bytes = snap.data?.bytes;
          return ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: SizedBox.square(
              dimension: size,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: bytes == null
                    ? Container(
                        key: const ValueKey('placeholder'),
                        color: Colors.white10,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.music_note,
                          size: size * 0.45,
                          color: Colors.white54,
                        ),
                      )
                    : Image.memory(
                        bytes,
                        key: const ValueKey('image'),
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        width: size,
                        height: size,
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Teks artis. Untuk lagu tanpa tag, artis muncul setelah lagu diputar.
class ArtistText extends StatelessWidget {
  const ArtistText({super.key, required this.track, this.style});

  final Track track;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Artwork.updated,
      builder: (context, _, __) => FutureBuilder<ArtResult>(
        future: Artwork.cached(track),
        initialData: Artwork.peek(track),
        builder: (context, snap) {
          final artist = track.artist ?? snap.data?.artist;
          final text = (artist == null || artist.isEmpty)
              ? (snap.connectionState == ConnectionState.done
                  ? 'Tidak dikenal'
                  : '')
              : artist;
          return Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          );
        },
      ),
    );
  }
}

class TrackTile extends StatelessWidget {
  const TrackTile({super.key, required this.track, required this.onTap});

  final Track track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: TrackArt(track: track, size: 48),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: ArtistText(track: track),
      trailing: Text(
        formatMs(track.durationMs),
        style: const TextStyle(color: Colors.white54),
      ),
    );
  }
}

class TrackList extends StatelessWidget {
  const TrackList({super.key, required this.tracks});

  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: tracks.length,
      itemBuilder: (_, i) => FadeInItem(
        index: i,
        child: TrackTile(
          track: tracks[i],
          onTap: () => audioHandler.playTracks(tracks, i),
        ),
      ),
    );
  }
}

class TrackListPage extends StatelessWidget {
  const TrackListPage({super.key, required this.title, required this.tracks});

  final String title;
  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: TrackList(tracks: tracks),
      bottomNavigationBar: const MiniPlayer(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => audioHandler.playTracks(tracks, 0),
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Putar semua'),
      ),
    );
  }
}

/// Dipakai untuk album (grid) dan artis (daftar).
class GroupView extends StatelessWidget {
  const GroupView({super.key, required this.groups, this.asGrid = false});

  final Map<String, List<Track>> groups;
  final bool asGrid;

  @override
  Widget build(BuildContext context) {
    final entries = groups.entries.toList();

    if (asGrid) {
      return GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.78,
        ),
        itemCount: entries.length,
        itemBuilder: (context, i) => FadeInItem(
          index: i,
          child: _AlbumCell(
            title: entries[i].key,
            tracks: entries[i].value,
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        return FadeInItem(
          index: i,
          child: ListTile(
            leading: TrackArt(track: e.value.first, size: 48),
            title: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${e.value.length} lagu'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => TrackListPage(title: e.key, tracks: e.value),
            )),
          ),
        );
      },
    );
  }
}

class _AlbumCell extends StatelessWidget {
  const _AlbumCell({required this.title, required this.tracks});

  final String title;
  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => TrackListPage(title: title, tracks: tracks),
      )),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (_, box) => TrackArt(
                track: tracks.first,
                size: box.maxWidth,
                radius: 12,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            '${tracks.length} lagu',
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Penjelajah folder. Tanda bintang menambah atau menghapus favorit.
class FolderView extends StatefulWidget {
  const FolderView({super.key, required this.tracks});

  final List<Track> tracks;

  @override
  State<FolderView> createState() => _FolderViewState();
}

class _FolderViewState extends State<FolderView> {
  String? _dir;

  String? _parentOf(String dir) {
    if (storageRootOf(dir) == dir) return null;
    return p.dirname(dir);
  }

  String _labelOf(String path) {
    if (path.endsWith('/emulated/0')) return 'Penyimpanan internal';
    if (path.startsWith('/storage/')) return 'Kartu SD (${p.basename(path)})';
    return p.basename(path);
  }

  @override
  Widget build(BuildContext context) {
    final folders = childFolders(_dir, widget.tracks);
    final here = _dir == null ? <Track>[] : tracksIn(_dir!, widget.tracks);

    return ValueListenableBuilder<Set<String>>(
      valueListenable: Store.favoriteFolders,
      builder: (context, favs, _) {
        final dir = _dir;
        final currentFav = dir != null && favs.contains(dir);
        final count = folders.length + here.length;

        return Column(
          children: [
            ListTile(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: dir == null
                    ? null
                    : () => setState(() => _dir = _parentOf(dir)),
              ),
              title: Text(dir == null ? 'Semua folder' : _labelOf(dir)),
              subtitle: Text(
                dir ?? 'Pilih lokasi penyimpanan',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: dir == null
                  ? null
                  : IconButton(
                      tooltip: currentFav
                          ? 'Hapus dari favorit'
                          : 'Tambah ke favorit',
                      icon: Icon(
                        currentFav
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: currentFav ? Colors.amber : null,
                      ),
                      onPressed: () => Store.toggleFavorite(dir),
                    ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                itemCount: count,
                itemBuilder: (context, i) {
                  if (i < folders.length) {
                    final f = folders[i];
                    final isFav = favs.contains(f);
                    return FadeInItem(
                      index: i,
                      child: ListTile(
                        leading: const Icon(Icons.folder_outlined),
                        title: Text(
                          dir == null ? _labelOf(f) : p.basename(f),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${songsUnder(f, widget.tracks).length} lagu',
                        ),
                        onTap: () => setState(() => _dir = f),
                        trailing: IconButton(
                          icon: Icon(
                            isFav
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: isFav ? Colors.amber : null,
                          ),
                          onPressed: () => Store.toggleFavorite(f),
                        ),
                      ),
                    );
                  }
                  final j = i - folders.length;
                  return TrackTile(
                    track: here[j],
                    onTap: () => audioHandler.playTracks(here, j),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}