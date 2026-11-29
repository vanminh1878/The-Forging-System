import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pushes use a high importance channel, so they pop up', () {
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(
      manifest,
      matches(RegExp(
          r'default_notification_channel_id"\s+android:value="@string/push_channel_id"')),
    );
    final activity =
        File('android/app/src/main/kotlin/vn/hvp/hvp_forging/MainActivity.kt')
            .readAsStringSync();
    expect(activity, contains('R.string.push_channel_id'));
    expect(activity, contains('NotificationManager.IMPORTANCE_HIGH'));
  });

  test(
      'release builds keep the constructors of the ML Kit component registrars',
      () {
    final file = File('android/app/proguard-rules.pro');
    expect(file.existsSync(), isTrue,
        reason:
            'without it the check-in camera does not open in release builds');
    expect(
      file.readAsStringSync(),
      matches(RegExp(
          r'-keep class \* implements com\.google\.firebase\.components\.ComponentRegistrar\s*\{\s*<init>\(\);\s*\}')),
    );
  });
}
