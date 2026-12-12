import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/design/spotlight.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/widgets/hvp_button.dart';
import 'package:hvp_forging/features/rank_trial/domain/rank_trial.dart';
import 'package:hvp_forging/features/rank_trial/presentation/screens/rank_trial_detail_screen.dart';

import 'fixtures.dart';

final _pass = find.widgetWithText(HvpButton, 'ĐẠT');
final _fail = find.widgetWithText(HvpButton, 'KHÔNG ĐẠT');
final _back = find.widgetWithText(HvpButton, 'VỀ DANH SÁCH');

/// The confirm sheet repeats the label of the button that opened it.
Future<void> _confirm(WidgetTester tester, Finder button) async {
  await tester.tap(button.last);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  // The screen is longer than a phone: lay out the scroll before tapping.
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('RT-06 shows what the learner sent', (tester) async {
    await pumpRankTrials(tester, FakeRankTrials(), openTrialId: 't1');

    expect(find.text('CHI TIẾT THÍ SINH'), findsOneWidget);
    expect(find.text('NGUYỄN VĂN AN'), findsOneWidget);
    expect(find.text('THE FIGHTER'), findsOneWidget);
    expect(find.text('THE UNBROKEN'), findsOneWidget);
    expect(find.text('15.200'), findsOneWidget);
    expect(find.text('15.000'), findsOneWidget);
    expect(find.text('12,5 tháng'), findsOneWidget);
    expect(find.text('Không'), findsOneWidget);
    expect(find.text('12 ngày'), findsOneWidget);
    expect(find.text('Gửi 01/03/2026'), findsOneWidget);
    expect(find.text('Coach chấm'), findsOneWidget);
    expect(_pass, findsOneWidget);
    expect(_fail, findsOneWidget);
  });

  testWidgets('RT-06 pass is confirmed, sent once and returns to the queue',
      (tester) async {
    final repo = FakeRankTrials();
    await pumpRankTrials(tester, repo);
    await tester.tap(find.text('NGUYỄN VĂN AN'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '  Kỹ thuật tốt  ');

    await _tap(tester, _pass);
    expect(
        find.textContaining('sẽ được nâng lên The Unbroken'), findsOneWidget);
    await _confirm(tester, _pass);

    expect(repo.decisions.single.decision, RankTrialDecision.pass);
    expect(repo.decisions.single.id, 't1');
    expect(repo.decisions.single.note, '  Kỹ thuật tốt  ',
        reason: 'the repository trims');
    expect(find.text('THĂNG CẤP'), findsOneWidget);
    expect(find.text('THE UNBROKEN'), findsOneWidget);
    expect(find.text('Đã nâng lên hạng VI và gửi thông báo cho học viên.'),
        findsOneWidget);

    await _tap(tester, _back);
    expect(find.byType(RankTrialDetailScreen), findsNothing);
    expect(repo.queueCalls.length, 2, reason: 'the queue reloads on return');
  });

  testWidgets('a screen opened by its address returns to the queue',
      (tester) async {
    final repo = FakeRankTrials();
    await pumpRankTrials(tester, repo, startOnTrialId: 't1');
    expect(repo.queueCalls, isEmpty);

    await _tap(tester, _pass);
    await _confirm(tester, _pass);
    await _tap(tester, _back);

    expect(find.byType(RankTrialDetailScreen), findsNothing);
    expect(repo.queueCalls.length, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelling the confirmation sends nothing', (tester) async {
    final repo = FakeRankTrials();
    await pumpRankTrials(tester, repo, openTrialId: 't1');

    await _tap(tester, _fail);
    await tester.tap(find.text('HUỶ'));
    await tester.pumpAndSettle();

    expect(repo.decisions, isEmpty);
    expect(find.byType(RankTrialDetailScreen), findsOneWidget);
  });

  testWidgets('RT-08 the admin rejects an honorary rank', (tester) async {
    final repo = FakeRankTrials(items: <RankTrial>[adminTrial]);
    await pumpRankTrials(tester, repo,
        audience: RankTrialAudience.admin, openTrialId: 't7');

    await _tap(tester, _fail);
    await _confirm(tester, _fail);

    expect(repo.decisions.single.decision, RankTrialDecision.fail);
    expect(find.text('Đã ghi nhận kết quả Không đạt.'), findsOneWidget);
  });

  testWidgets('buttons lock while the decision is in flight', (tester) async {
    final repo = FakeRankTrials()..decideGate = Completer<void>();
    await pumpRankTrials(tester, repo, openTrialId: 't1');

    await _tap(tester, _pass);
    await tester.tap(_pass.last);
    // The spinner never settles, so advance the sheet by hand.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final buttons = tester.widgetList<HvpButton>(find.byType(HvpButton));
    expect(buttons.every((b) => b.onPressed == null), isTrue);
    expect(buttons.where((b) => b.loading).length, 1);
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RankTrialDetailScreen), findsOneWidget,
        reason: 'back is blocked until the server answers');
    expect(repo.decisions.length, 1);

    repo.decideGate!.complete();
    await tester.pumpAndSettle();
    expect(_back, findsOneWidget);
  });

  testWidgets('a refusal stays on screen, keeps the note and reloads',
      (tester) async {
    final repo = FakeRankTrials(
      decideError: const ApiException(
        code: 'GATES_NOT_MET',
        statusCode: 422,
        message: 'Học viên không còn đáp ứng điều kiện.',
      ),
    );
    await pumpRankTrials(tester, repo, openTrialId: 't1');
    await tester.enterText(find.byType(TextFormField), 'Ghi chú giữ lại');

    await _tap(tester, _pass);
    await _confirm(tester, _pass);

    expect(find.text('Học viên không còn đáp ứng điều kiện.'), findsOneWidget);
    expect(find.byType(RankTrialDetailScreen), findsOneWidget);
    expect(find.text('Ghi chú giữ lại'), findsOneWidget);
  });

  testWidgets('a request decided meanwhile turns read-only', (tester) async {
    final repo = FakeRankTrials(
      decideError: const ApiException(
        code: 'TRIAL_ALREADY_DECIDED',
        statusCode: 409,
        message: 'Yêu cầu này đã được xử lý.',
      ),
    );
    await pumpRankTrials(tester, repo, openTrialId: 't1');
    repo.items = <RankTrial>[
      trial(status: RankTrialStatus.failed, resultNote: 'Chưa đạt'),
    ];

    await _tap(tester, _pass);
    await _confirm(tester, _pass);

    expect(find.text('KHÔNG ĐẠT'), findsOneWidget);
    expect(find.text('Chưa đạt'), findsOneWidget);
    expect(_pass, findsNothing);
    expect(_fail, findsNothing);
  });

  testWidgets('the note stops at 500 characters and 250 emoji', (tester) async {
    final repo = FakeRankTrials();
    await pumpRankTrials(tester, repo, openTrialId: 't1');
    final field = find.byType(TextFormField);

    await tester.enterText(field, 'a' * 501);
    await tester.pump();
    expect(find.textContaining('500/500'), findsOneWidget);

    await tester.enterText(field, '🥊' * 251);
    await _tap(tester, _pass);
    expect(find.text('Ghi chú tối đa 500 ký tự.'), findsOneWidget);
    expect(repo.decisions, isEmpty);
  });

  testWidgets('the two decisions stack on a narrow phone', (tester) async {
    await pumpRankTrials(tester, FakeRankTrials(), openTrialId: 't1');
    await tester.ensureVisible(_fail);
    expect(tester.getTopLeft(_fail).dy, tester.getTopLeft(_pass).dy);

    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    await tester.pumpAndSettle();
    await tester.ensureVisible(_fail);
    expect(
        tester.getTopLeft(_fail).dy, greaterThan(tester.getTopLeft(_pass).dy));
    expect(tester.takeException(), isNull);
  });

  for (final (width, name) in <(double, String)>[
    (390, 'Trần Bình'),
    (390, 'Nguyễn Văn An'),
    (390, 'Lê Hoàng Phương Thảo'),
    (320, 'Nguyễn Hoàng Phương Thảo Nguyên'),
  ]) {
    testWidgets('"$name" stands inside the light at $width', (tester) async {
      await pumpRankTrials(
          tester, FakeRankTrials(items: <RankTrial>[trial(memberName: name)]),
          openTrialId: 't1');
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      await tester.pumpAndSettle();
      await _tap(tester, _pass);
      await _confirm(tester, _pass);

      final lamps = tester.getRect(find.byType(HvpSpotlight));
      final sx = lamps.width / HvpSpotlight.designWidth;
      final sy = lamps.height / HvpSpotlight.designHeight;
      final oval = Rect.fromLTRB(
        lamps.left + HvpSpotlight.pool.left * sx,
        lamps.top + HvpSpotlight.pool.top * sy,
        lamps.left + HvpSpotlight.pool.right * sx,
        lamps.top + HvpSpotlight.pool.bottom * sy,
      );
      final text = find.byWidgetPredicate((widget) =>
          widget is Text &&
          widget.data?.replaceAll('\n', ' ') == name.toUpperCase());
      for (final corner in <Offset>[
        tester.getTopLeft(text),
        tester.getBottomRight(text),
      ]) {
        final dx = (corner.dx - oval.center.dx) / (oval.width / 2);
        final dy = (corner.dy - oval.center.dy) / (oval.height / 2);
        expect(dx * dx + dy * dy, lessThanOrEqualTo(1.0));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a coach cannot decide an admin rank', (tester) async {
    final repo = FakeRankTrials(items: <RankTrial>[trial(), adminTrial]);
    await pumpRankTrials(tester, repo, openTrialId: 't7');

    expect(find.text('Hạng này do Quản trị viên phê duyệt.'), findsOneWidget);
    expect(_pass, findsNothing);
    expect(_fail, findsNothing);
  });

  testWidgets('a missing request says so and offers the way back',
      (tester) async {
    final repo = FakeRankTrials(
      detailError: const ApiException(
          code: 'NOT_FOUND', statusCode: 404, message: 'Rank trial not found'),
    );
    await pumpRankTrials(tester, repo, openTrialId: 'gone');

    expect(find.text('YÊU CẦU KHÔNG CÒN TỒN TẠI'), findsOneWidget);
    expect(find.text('Rank trial not found'), findsNothing);
    await tester.tap(find.text('QUAY LẠI'));
    await tester.pumpAndSettle();
    expect(find.byType(RankTrialDetailScreen), findsNothing);
  });

  testWidgets('a forbidden request shows the server message', (tester) async {
    final repo = FakeRankTrials(
      detailError: const ApiException(
          code: 'FORBIDDEN',
          statusCode: 403,
          message: 'Bạn không có quyền xem Rank Trial của hạng này.'),
    );
    await pumpRankTrials(tester, repo, openTrialId: 't7');

    expect(find.text('Bạn không có quyền xem Rank Trial của hạng này.'),
        findsOneWidget);
  });
}
