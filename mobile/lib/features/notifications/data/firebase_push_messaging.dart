import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../domain/push_messaging.dart';

/// [PushMessaging] over Firebase Cloud Messaging.
class FirebasePushMessaging implements PushMessaging {
  FirebasePushMessaging._(this._fcm);

  final FirebaseMessaging _fcm;

  /// Starts Firebase from the platform config file (`google-services.json` / `GoogleService-Info.plist`).
  /// Without one, or on the web, the app runs the same with push switched off.
  static Future<PushMessaging> start() async {
    if (kIsWeb) return const NoPushMessaging();
    try {
      await Firebase.initializeApp();
      return FirebasePushMessaging._(FirebaseMessaging.instance);
    } catch (e) {
      debugPrint('Push is off: Firebase is not configured ($e)');
      return const NoPushMessaging();
    }
  }

  @override
  bool get isAvailable => true;

  static bool _granted(NotificationSettings s) =>
      s.authorizationStatus == AuthorizationStatus.authorized ||
      s.authorizationStatus == AuthorizationStatus.provisional;

  @override
  Future<bool> isAllowed() async =>
      _granted(await _fcm.getNotificationSettings());

  @override
  Future<bool> requestPermission() async =>
      _granted(await _fcm.requestPermission());

  @override
  Future<String?> token() => _fcm.getToken();

  @override
  Stream<String> get tokenChanges => _fcm.onTokenRefresh;

  @override
  Stream<PushNote> get received => FirebaseMessaging.onMessage.map(_note);

  @override
  Stream<PushNote> get opened =>
      FirebaseMessaging.onMessageOpenedApp.map(_note);

  @override
  Future<PushNote?> launchedBy() async {
    final message = await _fcm.getInitialMessage();
    return message == null ? null : _note(message);
  }

  static PushNote _note(RemoteMessage m) => PushNote(
        event: '${m.data['event'] ?? ''}',
        title: m.notification?.title ?? '',
        body: m.notification?.body ?? '',
        notificationId: m.data['notificationId']?.toString(),
      );
}
