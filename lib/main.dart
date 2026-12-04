import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import 'core/accent.dart';
import 'core/audio_handler.dart';
import 'core/cover_notice.dart';
import 'core/store.dart';
import 'core/theme.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.init();
  await CoverNotice.init();

  audioHandler = await AudioService.init(
    builder: () => MusicHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'id.musik.playback',
      androidNotificationChannelName: 'Pemutar musik',
      androidStopForegroundOnPause: true,
    ),
  );

  watchAccent(audioHandler.currentTrack);
  runApp(const MusicApp());
}

class MusicApp extends StatelessWidget {
  const MusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Musik',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      themeMode: ThemeMode.dark,
      home: const HomeScreen(),
    );
  }
}