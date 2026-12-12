import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/features/notifications_admin/domain/notification_admin_rules.dart';
import 'package:hvp_forging/features/notifications_admin/domain/notification_template.dart';
import 'package:hvp_forging/features/notifications_admin/domain/template_catalog.dart';

NotificationTemplate _t(String event,
        {String title = 'Ab', String body = 'Cd'}) =>
    NotificationTemplate(
        eventType: event, title: title, body: body, isEnabled: true);

void main() {
  group('title and body length', () {
    test('title boundaries 1 / 2 / 120 / 121', () {
      expect(NotificationAdminRules.title('a'), isNotNull);
      expect(NotificationAdminRules.title('ab'), isNull);
      expect(NotificationAdminRules.title('a' * 120), isNull);
      expect(NotificationAdminRules.title('a' * 121),
          'Tiêu đề phải từ 2 đến 120 ký tự.');
    });

    test('body boundaries 1 / 2 / 1000 / 1001', () {
      expect(NotificationAdminRules.body('a'), isNotNull);
      expect(NotificationAdminRules.body('ab'), isNull);
      expect(NotificationAdminRules.body('a' * 1000), isNull);
      expect(NotificationAdminRules.body('a' * 1001),
          'Nội dung phải từ 2 đến 1000 ký tự.');
    });

    test('empty and spaces only are trimmed away', () {
      expect(NotificationAdminRules.title(null), 'Nhập tiêu đề.');
      expect(NotificationAdminRules.title(''), 'Nhập tiêu đề.');
      expect(NotificationAdminRules.body('   \n '), 'Nhập nội dung.');
      expect(NotificationAdminRules.title('  a  '), isNotNull);
      expect(NotificationAdminRules.title('  ${'a' * 120}  '), isNull);
    });

    test('emoji counts as two units, like the server', () {
      expect(NotificationAdminRules.title('🔥' * 60), isNull);
      expect(NotificationAdminRules.title('🔥' * 61), isNotNull);
    });

    test('Vietnamese (NFC and NFD), full-width and special characters pass',
        () {
      expect(NotificationAdminRules.title('Đóng băng gói tập'), isNull);
      // "ấ" decomposed into base letter and two combining marks.
      expect(NotificationAdminRules.title('ấ'), isNull);
      expect(NotificationAdminRules.title('ＨＶＰ'), isNull);
      expect(NotificationAdminRules.body('<b> & "x" \' ; --'), isNull);
    });
  });

  group('variables', () {
    test('lists each variable once, in order', () {
      expect(
          NotificationAdminRules.variablesIn(
              '{remain} tới {nextRank} {remain}'),
          <String>['remain', 'nextRank']);
      expect(NotificationAdminRules.variablesIn('{ dp } {} {a-b}'), isEmpty);
    });

    test('refuses a variable the event does not provide', () {
      expect(
          NotificationAdminRules.variables('+{dp} DP', <String>['dp']), isNull);
      expect(NotificationAdminRules.variables('{dp} {name}', <String>['dp']),
          'Biến {name} không dùng được trong mẫu này.');
      expect(
          NotificationAdminRules.variables('{DP}', <String>['dp']), isNotNull);
    });

    test('preview fills samples and keeps unknown braces', () {
      expect(
          NotificationAdminRules.preview(
              '+{dp} DP {x}', <String, String>{'dp': '100'}),
          '+100 DP {x}');
    });
  });

  group('catalog', () {
    test('covers the ten events the server lets an admin edit', () {
      expect(TemplateCatalog.byEvent.keys, <String>[
        'SESSION_COMPLETED',
        'NEAR_RANK',
        'RANK_EARNED',
        'STREAK_WARNING',
        'STREAK_LOST',
        'INACTIVE_7D',
        'ARMORY_READY',
        'MEMBERSHIP_EXPIRE',
        'COMEBACK_BONUS',
        'LEADERBOARD_TOP',
      ]);
    });

    test('an unknown event keeps the variables it already has', () {
      final info = TemplateCatalog.of(
          _t('NEW_EVENT', title: 'Hi {who}', body: 'Còn {days} ngày'));
      expect(info.name, 'NEW_EVENT');
      expect(info.variables.keys, <String>['who', 'days']);
    });

    test('sorts by catalog order, unknown events last', () {
      final sorted = TemplateCatalog.sorted(<NotificationTemplate>[
        _t('ZZZ'),
        _t('LEADERBOARD_TOP'),
        _t('AAA'),
        _t('SESSION_COMPLETED'),
      ]);
      expect(sorted.map((t) => t.eventType),
          <String>['SESSION_COMPLETED', 'LEADERBOARD_TOP', 'AAA', 'ZZZ']);
    });
  });
}
