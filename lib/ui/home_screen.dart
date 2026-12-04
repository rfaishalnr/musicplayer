import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../core/audio_handler.dart';
import '../core/library.dart';
import '../core/store.dart';
import '../core/theme.dart';
import 'library_views.dart';
import 'mini_player.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _library = Library();
  List<Track> _all = [];
  List<Track> _sorted = [];
  String _status = 'Memindai musik...';
  bool _loading = true;
  bool _denied = false;
  int _tab = 0;
  SortMode _sort = SortMode.title;
  bool _ascending = true;
  DateTime? _lastBack;

  static const _titles = ['Beranda', 'Lagu', 'Album', 'Artis', 'Folder'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _denied = false;
      _status = 'Meminta izin...';
    });
    final granted = await _library.requestPermission();
    if (!granted) {
      if (!mounted) return;
      setState(() {
        _denied = true;
        _loading = false;
      });
      return;
    }
    final tracks = await _library.scan(onStatus: (s) {
      if (mounted) setState(() => _status = s);
    });
    if (!mounted) return;
    setState(() {
      _all = tracks;
      _applySort();
      _loading = false;
    });
  }

  void _applySort() => _sorted = sortTracks(_all, _sort, _ascending);

  void _openSort() {
    showModalBottomSheet(
      context: context,
      backgroundColor: kSurface,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in SortMode.values)
              ListTile(
                title: Text(m.label),
                trailing: _sort == m
                    ? Icon(
                        _ascending
                            ? Icons.arrow_upward
                            : Icons.arrow_downward,
                      )
                    : null,
                onTap: () {
                  setState(() {
                    if (_sort == m) {
                      _ascending = !_ascending;
                    } else {
                      _sort = m;
                      _ascending = true;
                    }
                    _applySort();
                  });
                  Navigator.pop(sheetContext);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(_status),
          ],
        ),
      );
    }
    if (_denied) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Izin membaca musik dibutuhkan'),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Beri izin')),
          ],
        ),
      );
    }
    if (_all.isEmpty) {
      return const Center(child: Text('Tidak ada lagu ditemukan'));
    }

    final Widget page = switch (_tab) {
      0 => HomeTab(all: _all),
      1 => TrackList(tracks: _sorted),
      2 => GroupView(
          groups: groupTracks(_sorted, (t) => t.album ?? 'Tanpa album'),
          asGrid: true,
        ),
      3 => GroupView(
          groups: groupTracks(_sorted, (t) => t.artist ?? 'Tanpa artis'),
        ),
      _ => FolderView(tracks: _all),
    };

    return KeyedSubtree(key: ValueKey(_tab), child: page);
  }

  @override
  Widget build(BuildContext context) {
    final showSort = _tab >= 1 && _tab <= 3;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_tab != 0) {
          setState(() => _tab = 0);
          return;
        }
        final now = DateTime.now();
        if (_lastBack != null &&
            now.difference(_lastBack!) < const Duration(seconds: 2)) {
          SystemNavigator.pop();
          return;
        }
        _lastBack = now;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(
            content: Text('Tekan sekali lagi untuk keluar'),
            duration: Duration(seconds: 2),
          ));
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_titles[_tab]),
          actions: [
            if (showSort)
              IconButton(
                icon: const Icon(Icons.sort),
                tooltip: 'Urutkan',
                onPressed: _openSort,
              ),
          ],
        ),
        body: _body(),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayer(),
            NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Beranda',
                ),
                NavigationDestination(
                  icon: Icon(Icons.music_note_outlined),
                  selectedIcon: Icon(Icons.music_note),
                  label: 'Lagu',
                ),
                NavigationDestination(
                  icon: Icon(Icons.album_outlined),
                  selectedIcon: Icon(Icons.album),
                  label: 'Album',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'Artis',
                ),
                NavigationDestination(
                  icon: Icon(Icons.folder_outlined),
                  selectedIcon: Icon(Icons.folder),
                  label: 'Folder',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.all});

  final List<Track> all;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  late List<Track> _picks;

  @override
  void initState() {
    super.initState();
    _reshuffle();
  }

  @override
  void didUpdateWidget(covariant HomeTab old) {
    super.didUpdateWidget(old);
    if (old.all.length != widget.all.length) _reshuffle();
  }

  void _reshuffle() {
    final copy = [...widget.all]..shuffle(Random());
    _picks = copy.take(12).toList();
  }

  void _openFolder(BuildContext context, String dir) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TrackListPage(
        title: p.basename(dir),
        tracks: songsUnder(dir, widget.all),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final byPath = {for (final t in widget.all) t.path: t};

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        _Section(
          title: 'Folder favorit',
          child: ValueListenableBuilder<Set<String>>(
            valueListenable: Store.favoriteFolders,
            builder: (context, favs, _) {
              if (favs.isEmpty) {
                return const _Hint(
                  'Buka tab Folder, lalu tekan bintang untuk menambah favorit.',
                );
              }
              final sorted = favs.toList()..sort();
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in sorted)
                    ActionChip(
                      backgroundColor: kSurfaceHigh,
                      side: const BorderSide(color: Colors.white12),
                      avatar: const Icon(Icons.folder_rounded,
                          size: 18, color: kAccent),
                      label: Text(p.basename(f)),
                      onPressed: () => _openFolder(context, f),
                    ),
                ],
              );
            },
          ),
        ),
        _Section(
          title: 'Terakhir diputar',
          child: ValueListenableBuilder<List<String>>(
            valueListenable: Store.recentPaths,
            builder: (context, paths, _) {
              final recent = [
                for (final id in paths)
                  if (byPath[id] != null) byPath[id]!,
              ];
              if (recent.isEmpty) {
                return const _Hint('Lagu yang kamu putar akan muncul di sini.');
              }
              return _HorizontalCards(tracks: recent);
            },
          ),
        ),
        _Section(
          title: 'Acak untuk kamu',
          trailing: IconButton(
            icon: const Icon(Icons.shuffle, color: kAccent),
            tooltip: 'Acak ulang',
            onPressed: () => setState(_reshuffle),
          ),
          child: _HorizontalCards(tracks: _picks),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: const TextStyle(color: kMuted));
  }
}

class _HorizontalCards extends StatelessWidget {
  const _HorizontalCards({required this.tracks});

  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    if (tracks.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 178,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: tracks.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => FadeInItem(
          index: i,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => audioHandler.playTracks(tracks, i),
            child: SizedBox(
              width: 130,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TrackArt(track: tracks[i], size: 130, radius: 12),
                  const SizedBox(height: 6),
                  Text(
                    tracks[i].title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}