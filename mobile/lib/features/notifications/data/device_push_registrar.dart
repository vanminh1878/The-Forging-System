import 'dart:async';

import '../../auth/domain/auth_user.dart';
import '../../auth/domain/push_registrar.dart';
import '../domain/push_messaging.dart';

/// Keeps the server told which push token belongs to the signed-in user (`/auth/devices`).
class DevicePushRegistrar implements PushRegistrar {
  DevicePushRegistrar(this._messaging, this._registry, this._platform);

  final PushMessaging _messaging;
  final DeviceTokenRegistry _registry;
  final DevicePlatform _platform;

  StreamSubscription<String>? _changes;
  String? _token;

  @override
  Future<void> onSignedIn(AuthUser user) async {
    if (!_messaging.isAvailable) return;
    await _changes?.cancel();
    // A failure to register is retried at the next sign-in or token change.
    _changes = _messaging.tokenChanges
        .listen((t) => unawaited(_register(t).catchError((Object _) {})));
    final token = await _messaging.token();
    if (token != null) await _register(token);
  }

  @override
  Future<void> onSigningOut() async {
    await _changes?.cancel();
    _changes = null;
    if (!_messaging.isAvailable) return;
    final token = _token ?? await _messaging.token();
    _token = null;
    if (token != null) await _registry.unregister(token);
  }

  Future<void> _register(String token) async {
    // iOS tokens come from Firebase too, so the server must send through Firebase and not straight to Apple.
    await _registry.register(
        token: token, platform: _platform, provider: 'FCM');
    _token = token;
  }
}
