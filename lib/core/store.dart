import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Store {
  Store._();

  static late SharedPreferences _prefs;
  static final favoriteFolders = ValueNotifier<Set<String>>(<String>{});
  static final recentPaths = ValueNotifier<List<String>>(<String>[]);

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    favoriteFolders.value = (_prefs.getStringList('fav_folders') ?? []).toSet();
    recentPaths.value = _prefs.getStringList('recent') ?? [];
  }

  static void toggleFavorite(String folder) {
    final next = {...favoriteFolders.value};
    if (next.contains(folder)) {
      next.remove(folder);
    } else {
      next.add(folder);
    }
    favoriteFolders.value = next;
    _prefs.setStringList('fav_folders', next.toList());
  }

  static void addRecent(String path) {
    final next = [path, ...recentPaths.value.where((e) => e != path)]
        .take(20)
        .toList();
    recentPaths.value = next;
    _prefs.setStringList('recent', next);
  }
}