import 'package:flutter/material.dart';

const kBg = Color(0xFF0E0F12);
const kSurface = Color(0xFF16181D);
const kSurfaceHigh = Color(0xFF1E2127);
const kAccent = Color(0xFF9FB7C9);
const kMuted = Color(0xFF9AA0A6);

/// Satu tema untuk seluruh aplikasi. Warna di sini tetap, tidak berubah
/// mengikuti sampul. Warna dinamis hanya dipakai di full player.
ThemeData appTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: kBg,
    canvasColor: kBg,
    colorScheme: const ColorScheme.dark(
      primary: kAccent,
      onPrimary: Colors.black87,
      secondary: kAccent,
      surface: kSurface,
      onSurface: Colors.white,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: kBg,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: kSurface,
      indicatorColor: kAccent.withValues(alpha: 0.18),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? Colors.white : kMuted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          color: s.contains(WidgetState.selected) ? Colors.white : kMuted,
        ),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      textColor: Colors.white,
      iconColor: Colors.white70,
    ),
  );
}