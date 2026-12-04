import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notifikasi progres saat cover album diunduh dari internet.
class CoverNotice {
  CoverNotice._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _id = 1001;
  static const _channelId = 'cover_download';
  static int _active = 0;
  static bool _ready = false;

  static Future<void> init() async {
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ));
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    _ready = true;
  }

  static Future<void> begin(String title) async {
    if (!_ready) return;
    _active++;
    await _show(
      'Mengunduh cover album',
      title,
      ongoing: true,
      indeterminate: true,
    );
  }

  static Future<void> end(String title, {required bool ok}) async {
    if (!_ready) return;
    _active = (_active - 1).clamp(0, 9999);
    if (_active > 0) return;
    await _show(
      ok ? 'Cover album tersimpan' : 'Cover album tidak ditemukan',
      title,
      ongoing: false,
    );
    // Notifikasi hasil hilang sendiri setelah beberapa detik.
    Future.delayed(const Duration(seconds: 4), () {
      if (_active == 0) _plugin.cancel(_id);
    });
  }

  static Future<void> _show(
    String head,
    String body, {
    required bool ongoing,
    bool indeterminate = false,
  }) {
    return _plugin.show(
      _id,
      head,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Unduhan cover',
          channelDescription: 'Progres pengunduhan cover album',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: ongoing,
          autoCancel: !ongoing,
          onlyAlertOnce: true,
          showProgress: indeterminate,
          indeterminate: indeterminate,
          maxProgress: 0,
          progress: 0,
        ),
      ),
    );
  }
}