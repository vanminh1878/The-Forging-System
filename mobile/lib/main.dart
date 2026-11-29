import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/hvp_app.dart';
import 'core/storage/storage_providers.dart';
import 'features/app_update/presentation/app_update_providers.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'features/notifications/data/firebase_push_messaging.dart';
import 'features/notifications/presentation/push_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final messaging = await FirebasePushMessaging.start();
  final build = await _buildNumber();
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        pushMessagingProvider.overrideWithValue(messaging),
        pushRegistrarProvider
            .overrideWith((ref) => ref.watch(devicePushRegistrarProvider)),
        installedBuildProvider.overrideWithValue(build),
      ],
      child: const HvpApp(),
    ),
  );
}

/// Null when the platform cannot tell: the app then never asks to update.
Future<int?> _buildNumber() async {
  try {
    return int.tryParse((await PackageInfo.fromPlatform()).buildNumber);
  } catch (_) {
    return null;
  }
}
