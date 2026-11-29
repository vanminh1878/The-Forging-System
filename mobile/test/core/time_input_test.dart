import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/utils/time_input.dart';
import 'package:hvp_forging/core/widgets/hvp_time_field.dart';
import 'package:hvp_forging/core/widgets/hvp_time_wheel.dart';

import '../helpers/test_harness.dart';

String _typed(String raw) => const HmInputFormatter()
    .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: raw))
    .text;

void main() {
  group('parseHm / formatHm', () {
    test('accepts 24-hour times, with or without the leading zero', () {
      expect(parseHm('00:00'), const TimeOfDay(hour: 0, minute: 0));
      expect(parseHm('6:05'), const TimeOfDay(hour: 6, minute: 5));
      expect(parseHm(' 23:59 '), const TimeOfDay(hour: 23, minute: 59));
      expect(formatHm(const TimeOfDay(hour: 6, minute: 5)), '06:05');
    });

    test('rejects out-of-range, malformed and empty input', () {
      for (final bad in <String?>[
        null,
        '',
        '   ',
        '24:00',
        '12:60',
        '12:5',
        '1230',
        'ab:cd',
        '12:30:00',
        '１２:３０', // full-width digits
        '-1:30',
      ]) {
        expect(parseHm(bad), isNull, reason: '"$bad"');
        expect(validateHm(bad), invalidHmMessage, reason: '"$bad"');
      }
      expect(validateHm('18:30'), isNull);
    });
  });

  group('HmInputFormatter', () {
    test('inserts the colon and caps the length', () {
      expect(_typed('1'), '1');
      expect(_typed('18'), '18');
      expect(_typed('183'), '18:3');
      expect(_typed('1830'), '18:30');
      expect(_typed('183099'), '18:30');
    });

    test('blocks letters, spaces, emoji and symbols', () {
      expect(_typed('ab12'), '12');
      expect(_typed('1 8:3 0'), '18:30');
      expect(_typed('1😀8'), '18');
      expect(_typed('-+*#'), '');
      expect(_typed('Một'), '');
    });

    test('keeps a pasted time and pads a single-digit hour', () {
      expect(_typed('18:30'), '18:30');
      expect(_typed('6:30'), '06:30');
      expect(_typed('6:3099'), '06:30');
    });

    test('deleting the last digit after the colon drops the colon', () {
      expect(_typed('18:'), '18');
    });
  });

  Future<TextEditingController> pumpField(WidgetTester tester) async {
    final c = TextEditingController();
    addTearDown(c.dispose);
    await pumpHvp(
      tester,
      Scaffold(
          body: Padding(
              padding: const EdgeInsets.all(16),
              child: HvpTimeField(
                  label: 'Giờ bắt đầu',
                  controller: c,
                  required: true,
                  validator: validateHm))),
      overrides: const <Override>[],
    );
    return c;
  }

  Future<void> openWheel(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Chọn giờ'));
    await tester.pumpAndSettle();
  }

  String wheelValue(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const ValueKey<String>('time-wheel-value')))
      .data!;

  Finder wheel(String name) => find.byKey(ValueKey<String>('$name-wheel'));

  /// Drags the wheel up (positive [rows]) or down by whole rows.
  Future<void> scroll(WidgetTester tester, String name, int rows) async {
    final gesture = await tester.startGesture(tester.getCenter(wheel(name)));
    // The first move only wins the gesture; the second one scrolls the rows.
    await gesture.moveBy(Offset(0, -30 * rows.sign.toDouble()));
    await gesture.moveBy(Offset(0, -rows * HvpTimeWheel.itemExtent));
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets(
      'HvpTimeField: typing formats, the clock opens the wheels on that time',
      (tester) async {
    final c = await pumpField(tester);

    expect(find.text('Giờ bắt đầu *'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'x1y8z3w0');
    expect(c.text, '18:30');

    await openWheel(tester);
    expect(find.byType(TimePickerDialog), findsNothing);
    expect(wheelValue(tester), '18:30');

    await tester.tap(find.text('CHỌN'));
    await tester.pumpAndSettle();
    expect(c.text, '18:30');
  });

  testWidgets('time wheel: scrolling up and down changes hour and minute',
      (tester) async {
    final c = await pumpField(tester);
    await tester.enterText(find.byType(TextFormField), '1830');
    await openWheel(tester);

    await scroll(tester, 'hour', 2);
    await scroll(tester, 'minute', -3);
    expect(wheelValue(tester), '20:27');

    await tester.tap(find.text('CHỌN'));
    await tester.pumpAndSettle();
    expect(c.text, '20:27');
  });

  testWidgets('time wheel: both wheels loop past their ends', (tester) async {
    await pumpField(tester);
    await tester.enterText(find.byType(TextFormField), '2359');
    await openWheel(tester);

    await scroll(tester, 'hour', 1);
    await scroll(tester, 'minute', 1);

    expect(wheelValue(tester), '00:00');
  });

  testWidgets(
      'time wheel: cancelling keeps what was typed; an empty field starts at 18:00',
      (tester) async {
    final c = await pumpField(tester);
    await openWheel(tester);
    expect(wheelValue(tester), '18:00');

    await scroll(tester, 'hour', 1);
    await tester.tap(find.text('HUỶ'));
    await tester.pumpAndSettle();

    expect(c.text, isEmpty);
  });
}
