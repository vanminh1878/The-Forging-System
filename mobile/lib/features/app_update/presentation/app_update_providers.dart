import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/network_providers.dart';
import '../../../core/storage/storage_providers.dart';
import '../data/app_update_repository_impl.dart';
import '../domain/app_release.dart';

final appUpdateRepositoryProvider = Provider<AppUpdateRepository>(
    (ref) => AppUpdateRepositoryImpl(ref.watch(apiClientProvider)));

/// Build number of the running app; `main()` fills it in. Null (tests, unknown) = never ask to update.
final installedBuildProvider = Provider<int?>((ref) => null);

/// Store platform of this device; null where there is no store (web, desktop).
final storePlatformProvider = Provider<String?>((ref) {
  if (kIsWeb) return null;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => 'ANDROID',
    TargetPlatform.iOS => 'IOS',
    _ => null,
  };
});

final openStoreProvider = Provider<Future<void> Function(String url)>(
  (ref) => (url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  },
);

/// The release to compare against; null when it cannot or need not be known. A failed check asks nothing.
final appReleaseProvider = FutureProvider<AppRelease?>((ref) async {
  final platform = ref.watch(storePlatformProvider);
  if (ref.watch(installedBuildProvider) == null || platform == null) {
    return null;
  }
  try {
    return await ref.watch(appUpdateRepositoryProvider).release(platform);
  } catch (_) {
    return null;
  }
});

const String _dismissedKey = 'app_update_dismissed_build';

/// The newest build the user answered "later" to on this phone.
class DismissedUpdate extends Notifier<int> {
  @override
  int build() =>
      ref.watch(sharedPreferencesProvider).getInt(_dismissedKey) ?? 0;

  Future<void> dismiss(int build) async {
    state = build;
    await ref.read(sharedPreferencesProvider).setInt(_dismissedKey, build);
  }
}

final dismissedUpdateProvider =
    NotifierProvider<DismissedUpdate, int>(DismissedUpdate.new);

/// What to show about updating right now; null = nothing.
final updatePromptProvider =
    Provider<({UpdateNeed need, AppRelease release})?>((ref) {
  final build = ref.watch(installedBuildProvider);
  final release = ref.watch(appReleaseProvider).valueOrNull;
  if (build == null || release == null) return null;
  final need = updateNeed(build, release);
  if (need == UpdateNeed.none) return null;
  if (need == UpdateNeed.optional &&
      ref.watch(dismissedUpdateProvider) >= release.latestBuild) {
    return null;
  }
  return (need: need, release: release);
});
