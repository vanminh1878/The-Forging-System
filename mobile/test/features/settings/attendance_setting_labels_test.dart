import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/features/settings/domain/admin_setting.dart';
import 'package:hvp_forging/features/settings/presentation/setting_ui_metadata.dart';

void main() {
  test('the attendance settings have Vietnamese labels', () {
    for (final key in <String>[
      'points.session_ontime_dp',
      'points.session_drill_dp',
      'points.session_marks',
      'attendance.on_time_grace_minutes',
    ]) {
      final ui = settingUi(AdminSetting(
        key: key,
        group: 'POINTS',
        type: 'INT',
        value: 1,
        defaultValue: 1,
        description: 'English description',
        isDefault: true,
      ));
      expect(ui.title, isNot(key), reason: key);
      expect(ui.description, isNot('English description'), reason: key);
    }
  });
}
