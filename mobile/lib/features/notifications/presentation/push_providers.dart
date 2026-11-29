import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/storage_providers.dart';
import '../../auth/domain/push_registrar.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../data/device_push_registrar.dart';
import '../domain/push_messaging.dart';

/// Off by default (tests, web); `main()` puts the Firebase one in.
final pushMessagingProvider =
    Provider<PushMessaging>((ref) => const NoPushMessaging());

final devicePushRegistrarProvider = Provider<PushRegistrar>(
  (ref) => DevicePushRegistrar(
    ref.watch(pushMessagingProvider),
    ref.watch(deviceTokenRegistryProvider),
    currentDevicePlatform(),
  ),
);

String _seenKey(String userId) => 'push_prompt_seen:$userId';

/// Whether to invite the signed-in user to switch notifications on: once per account on this phone,
/// and only while the phone does not allow them yet.
final pushInviteProvider = FutureProvider<bool>((ref) async {
  final userId = ref.watch(currentUserIdProvider);
  final messaging = ref.watch(pushMessagingProvider);
  if (userId == null || !messaging.isAvailable) return false;
  // A forced password change comes first: do not cover that screen.
  if (ref.watch(currentUserProvider)?.mustChangePassword ?? false) return false;
  if (ref.watch(sharedPreferencesProvider).getBool(_seenKey(userId)) ?? false) {
    return false;
  }
  return !await messaging.isAllowed();
});

/// The user answered the invitation; [accept] asks the phone for the permission.
Future<void> answerPushInvite(WidgetRef ref, {required bool accept}) async {
  final user = ref.read(currentUserProvider);
  if (user == null) return;
  await ref.read(sharedPreferencesProvider).setBool(_seenKey(user.id), true);
  ref.invalidate(pushInviteProvider);
  if (accept && await ref.read(pushMessagingProvider).requestPermission()) {
    await ref.read(pushRegistrarProvider).onSignedIn(user);
  }
}
