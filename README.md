# Musik

Pemutar musik lokal untuk Android. Membaca lagu dari penyimpanan internal dan kartu SD, dengan tampilan folder, equalizer, bass boost, dan visualizer yang mengikuti lagu.

## Screenshot

| Beranda | Full player | Equalizer |
|---|---|---|
| ![Beranda](docs/screenshots/beranda.png) | ![Player](docs/screenshots/player.png) | ![Equalizer](docs/screenshots/equalizer.png) |

## Fitur

- **Beranda**: folder favorit, lagu terakhir diputar, dan acak untuk kamu.
- **Lagu, Album, Artis**: daftar dengan sort judul, artis, album, durasi, atau tanggal.
- **Folder**: penjelajah file seperti file manager, termasuk kartu SD. Tandai folder sebagai favorit.
- **Full player**: sampul, seek bar, shuffle, repeat, dan visualizer yang mengikuti lagu.
- **Equalizer**: 5 pita, preset (Datar, Bass, Vokal, Rock, Pop), bass boost, dan penguat volume.
- **Sampul dan artis otomatis**: jika sampul atau artis tidak ada di file, aplikasi mencarinya saat lagu diputar.
- **Notifikasi dan kontrol layar kunci** lewat audio service.
- Tekan kembali dua kali untuk keluar.

Rekaman suara (voice note, folder Voice Recorder, file PTT WhatsApp) otomatis dilewati.

## Instalasi

1. Unduh `musicplayer-v1.0.0.apk` dari halaman [Releases](../../releases).
2. Pasang di HP Android 7.0 ke atas (minimal API 24).
3. Jika diminta, izinkan pemasangan dari sumber tidak dikenal.
4. Saat pertama dibuka, setujui izin musik, notifikasi, dan mikrofon (untuk visualizer). Untuk membaca kartu SD, aktifkan juga **Akses ke semua file**.

## Build dari sumber

Butuh Flutter SDK dan JDK 17.

```bash
flutter pub get
flutter build apk --release
```

APK ada di `build/app/outputs/flutter-apk/app-release.apk`.

## Catatan

- Sampul dan artis dari internet memakai iTunes Search dan membutuhkan koneksi. Hasilnya disimpan di HP.
- Aplikasi ini hanya berjalan di Android. Plugin audio dan equalizer tidak tersedia di web atau desktop.
