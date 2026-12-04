import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';

import 'artwork.dart';
import 'library.dart';

const defaultAccent = Color(0xFF9FB7C9);

final accentColor = ValueNotifier<Color>(defaultAccent);

/// Warna aksen mengikuti sampul lagu yang sedang diputar.
void watchAccent(ValueListenable<Track?> current) {
  var token = 0;

  Future<void> update() async {
    final t = current.value;
    if (t == null) return;
    final id = ++token;
    final bytes = (await Artwork.cached(t)).bytes;
    if (bytes == null) {
      accentColor.value = defaultAccent;
      return;
    }
    final palette = await PaletteGenerator.fromImageProvider(
      MemoryImage(bytes),
      size: const Size(96, 96),
      maximumColorCount: 8,
    );
    // Abaikan hasil lama jika lagu sudah berganti di tengah proses.
    if (id != token) return;
    accentColor.value = palette.dominantColor?.color ?? defaultAccent;
  }

  current.addListener(update);
  Artwork.updated.addListener(update);
}