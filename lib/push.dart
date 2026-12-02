import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'store.dart';

/// Push notifications through Firebase Cloud Messaging.
/// Safe when Firebase is not configured: every call just does nothing.
class Push {
  static bool ready = false;
  static String? token;
  static String status = 'off'; // off | no_config | denied | on

  static final _local = FlutterLocalNotificationsPlugin();
  static const _channel = AndroidNotificationChannel('alerts_v3', 'تنبيهات CleverOp',
      description: 'تنبيهات المازوت والعلب والاشتراك', importance: Importance.max, playSound: true, enableVibration: true,
      sound: RawResourceAndroidNotificationSound('cleverop_alert'));

  static Future<bool> _init() async {
    if (ready) return true;
    if (kIsWeb) return false;
    try {
      await Firebase.initializeApp();
      await _local.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
      await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(_channel);
      await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n == null) return;
        _local.show(
          m.hashCode,
          n.title,
          n.body,
          NotificationDetails(
            android: AndroidNotificationDetails(_channel.id, _channel.name,
                channelDescription: _channel.description, importance: Importance.max, priority: Priority.max, playSound: true, enableVibration: true,
                sound: const RawResourceAndroidNotificationSound('cleverop_alert')),
          ),
        );
      });
      ready = true;
    } catch (_) {
      status = 'no_config';
    }
    return ready;
  }

  /// [ask] shows the system permission prompt. Without it, only registers when already allowed.
  static Future<void> register(Store s, {bool ask = false}) async {
    try {
      if (s.me == null || !(s.isOwner || s.isAdmin)) return;
      if (!await _init()) return;
      final m = FirebaseMessaging.instance;
      var p = await m.getNotificationSettings();
      if (p.authorizationStatus == AuthorizationStatus.notDetermined && ask) p = await m.requestPermission();
      if (p.authorizationStatus != AuthorizationStatus.authorized && p.authorizationStatus != AuthorizationStatus.provisional) {
        status = p.authorizationStatus == AuthorizationStatus.denied ? 'denied' : 'off';
        return;
      }
      final tk = await m.getToken();
      if (tk == null) return;
      token = tk;
      await _save(s, tk);
      status = 'on';
      m.onTokenRefresh.listen((t) {
        token = t;
        _save(s, t);
      });
    } catch (_) {}
  }

  static Future<void> _save(Store s, String tk) async {
    await s.cloud.post('/rest/v1/device_tokens?on_conflict=token', {
      'token': tk,
      'user_id': s.me!.id,
      'owner_id': s.me!.ownerId,
      'platform': 'android',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, merge: true);
  }

  static Future<void> unregister(Store s) async {
    try {
      final tk = token;
      if (tk != null) await s.cloud.delete('/rest/v1/device_tokens?token=eq.$tk');
    } catch (_) {}
  }
}
