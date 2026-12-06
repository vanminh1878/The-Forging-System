import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/widgets/hvp_bottom_sheet.dart';

import '../../helpers/test_harness.dart';

/// Shows a button that opens [open], taps it and waits for the sheet to settle.
Future<void> _openSheet(
  WidgetTester tester,
  void Function(BuildContext context) open,
) async {
  await pumpHvp(
    tester,
    Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => open(context),
          child: const Text('MỞ'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('MỞ'));
  await tester.pumpAndSettle();
}

void main() {
  // Newer Flutter versions assert when a ListTile sits under a coloured
  // DecoratedBox with no Material in between (its ink would be invisible). The
  // sheet surface has to be a Material so callers never wrap their content.
  testWidgets('a switch tile in the sheet needs no Material of its own',
      (tester) async {
    var on = false;
    await _openSheet(
      tester,
      (context) => showHvpSheet<void>(
        context,
        title: 'Đánh giá',
        builder: (_) => StatefulBuilder(
          builder: (context, setState) => SwitchListTile.adaptive(
            title: const Text('Thưởng điểm thái độ'),
            value: on,
            onChanged: (value) => setState(() => on = value),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Thưởng điểm thái độ'));
    await tester.pumpAndSettle();
    expect(on, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a list tile in the sheet is tappable without a Material of its own',
      (tester) async {
    var taps = 0;
    await _openSheet(
      tester,
      (context) => showHvpSheet<void>(
        context,
        title: 'Chọn',
        builder: (_) => ListTile(
          title: const Text('Dòng'),
          onTap: () => taps++,
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Dòng'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the option sheet returns the picked value', (tester) async {
    String? picked;
    await _openSheet(
      tester,
      (context) async {
        picked = await showOptionSheet<String>(
          context,
          title: 'Chu kỳ',
          selected: 'MONTH',
          options: const <SheetOption<String>>[
            SheetOption<String>(value: 'MONTH', label: 'Theo tháng'),
            SheetOption<String>(value: 'YEAR', label: 'Theo năm'),
          ],
        );
      },
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Theo năm'));
    await tester.pumpAndSettle();
    expect(picked, 'YEAR');
    expect(find.text('Theo năm'), findsNothing);
  });

  testWidgets('the confirm sheet resolves to true only when confirmed',
      (tester) async {
    bool? answer;
    await _openSheet(
      tester,
      (context) async {
        answer = await showConfirmSheet(
          context,
          title: 'Xoá',
          message: 'Không hoàn tác được.',
        );
      },
    );
    expect(find.text('Không hoàn tác được.'), findsOneWidget);

    await tester.tap(find.text('HUỶ'));
    await tester.pumpAndSettle();
    expect(answer, isFalse);
    expect(tester.takeException(), isNull);
  });
}
