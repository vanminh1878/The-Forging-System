import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/design/hvp_text_styles.dart';
import 'package:hvp_forging/core/design/hvp_theme.dart';
import 'package:hvp_forging/core/widgets/fireworks.dart';

Future<void> _pump(WidgetTester tester, Widget child,
    {bool reduceMotion = false, bool dark = true}) {
  HvpFonts.useGoogleFonts = false;
  return tester.pumpWidget(MaterialApp(
    theme: dark ? HvpTheme.dark() : HvpTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child,
      ),
    ),
  ));
}

Finder get _canvas => find.descendant(
    of: find.byType(Fireworks), matching: find.byType(CustomPaint));

void main() {
  for (final dark in <bool>[true, false]) {
    testWidgets(
        'fireworks play once and report the end (${dark ? 'dark' : 'light'})',
        (tester) async {
      var completed = 0;
      await _pump(tester, Fireworks(onCompleted: () => completed++),
          dark: dark);
      expect(_canvas, findsOneWidget);

      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeException(), isNull);
      expect(completed, 0);

      await tester.pumpAndSettle();
      expect(completed, 1);
    });
  }

  testWidgets('fireworks never take a tap from what is under them',
      (tester) async {
    var taps = 0;
    await _pump(
      tester,
      Stack(fit: StackFit.expand, children: <Widget>[
        Center(
            child: ElevatedButton(
                onPressed: () => taps++, child: const Text('XONG'))),
        const Fireworks(),
      ]),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('XONG'));

    expect(taps, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('nothing is drawn when the phone asks to reduce motion',
      (tester) async {
    await _pump(tester, const Fireworks(), reduceMotion: true);

    expect(_canvas, findsNothing);
    await tester.pumpAndSettle();
  });
}
