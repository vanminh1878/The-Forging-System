import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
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
