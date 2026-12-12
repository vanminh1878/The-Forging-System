import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/widgets/hvp_button.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/coach_attendance/domain/academy.dart';
import 'package:hvp_forging/features/coach_attendance/domain/coach_session.dart';
import 'package:hvp_forging/features/coach_attendance/domain/roster_member.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/coach_attendance_providers.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/screens/coach_session_screen.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/widgets/academy_results_view.dart';
import 'package:hvp_forging/features/schedule/domain/schedule_models.dart';
import 'package:hvp_forging/features/schedule/presentation/providers/schedule_providers.dart';

import '../../helpers/test_harness.dart';
import 'fixtures.dart';

/// [tall] keeps every row built; the theme tests keep the phone height.
Future<void> _pump(WidgetTester tester, FakeCoachAttendanceRepository repo,
    {DateTime? now, ThemeMode theme = ThemeMode.dark, bool tall = true}) async {
  await pumpHvp(
    tester,
    const CoachSessionScreen(sessionId: 's1', date: '2026-03-04'),
    themeMode: theme,
    overrides: <Override>[
      coachAttendanceRepositoryProvider.overrideWithValue(repo),
      scheduleTodayProvider.overrideWithValue(coachToday),
      currentUserIdProvider.overrideWithValue('coach1'),
      // The session starts at 18:30 in Vietnam (11:30 UTC).
      coachClockProvider.overrideWithValue(
          () => now ?? DateTime.parse('2026-03-04T12:00:00Z')),
    ],
  );
  if (tall) tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
  await tester.pumpAndSettle();
}

/// An exam session: waiting, passed, failed and not yet reviewed.
FakeCoachAttendanceRepository _examRepo({bool exam = true}) =>
    FakeCoachAttendanceRepository()
      ..onDay = ((_) async => <CoachSession>[sampleSession('s1', exam: exam)])
      ..onRoster = (_) async => <RosterMember>[
            sampleMember('1',
                name: 'An Chờ Kết Quả',
                status: SessionStatus.confirmedPass,
                percent: 90),
            sampleMember('2',
                name: 'Bình Đã Đạt',
                status: SessionStatus.confirmedPass,
                academy: AcademyResult.pass),
            sampleMember('3',
                name: 'Chi Thi Lại',
                status: SessionStatus.confirmedPass,
                academy: AcademyResult.fail),
            sampleMember('4', name: 'Dung Chưa Chấm'),
          ];

Future<void> _tap(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _row(String memberId) => find.byKey(ValueKey<String>(memberId));

/// Taps Đạt or Không đạt on one learner's row.
Future<void> _pick(WidgetTester tester, String memberId, String label) async {
  await tester
      .tap(find.descendant(of: _row(memberId), matching: find.text(label)));
  await tester.pumpAndSettle();
}

Future<void> _openResults(WidgetTester tester) => _tap(tester, 'KẾT QUẢ');

Finder _field(String label) => find.widgetWithText(TextFormField, label);

void main() {
  for (final theme in <ThemeMode>[ThemeMode.dark, ThemeMode.light]) {
    testWidgets('an exam session has two tabs that fit a phone ($theme)',
        (tester) async {
      await _pump(tester, _examRepo(), theme: theme, tall: false);
      expect(find.text('ĐIỂM DANH'), findsOneWidget);
      expect(find.text('ĐẠT 90%'), findsOneWidget);
      expect(find.text('BUỔI KIỂM TRA'), findsOneWidget);
      expect(find.text('Đăng ký'), findsOneWidget);
      expect(find.text('Tất cả 4'), findsOneWidget);
      expect(find.text('Chờ 1'), findsOneWidget);
      expect(find.textContaining('Đã đánh giá'), findsNothing);
      await _openResults(tester);
      expect(find.text('ĐÃ CÓ KẾT QUẢ'), findsOneWidget);
      expect(find.text('2/3'), findsOneWidget);
      expect(find.text('LƯU KẾT QUẢ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a regular session is unchanged: no tabs, three filters',
      (tester) async {
    await _pump(tester, _examRepo(exam: false));
    expect(find.text('KẾT QUẢ'), findsNothing);
    expect(find.text('Đã đánh giá (3)'), findsOneWidget);
    expect(find.text('BUỔI KIỂM TRA'), findsNothing);
    expect(find.textContaining('THE UNKNOWN'), findsWidgets);
  });

  testWidgets('before the session starts there is nothing to save',
      (tester) async {
    await _pump(tester, _examRepo(),
        now: DateTime.parse('2026-03-04T11:29:59Z'));
    await _openResults(tester);
    expect(find.textContaining('Chỉ đánh giá được từ giờ'), findsOneWidget);
    expect(find.text('Không đạt'), findsNothing);
    expect(find.text('LƯU KẾT QUẢ'), findsNothing);
  });

  testWidgets('with nobody passed it points to the attendance tab',
      (tester) async {
    final repo = FakeCoachAttendanceRepository()
      ..onDay = ((_) async => <CoachSession>[sampleSession('s1', exam: true)])
      ..onRoster =
          (_) async => <RosterMember>[sampleMember('1', name: 'An Chờ')];
    await _pump(tester, repo);
    await _openResults(tester);
    expect(find.text('CHƯA CÓ AI ĐỂ GHI KẾT QUẢ'), findsOneWidget);
    expect(find.text('LƯU KẾT QUẢ'), findsNothing);
    await _tap(tester, 'SANG ĐIỂM DANH');
    expect(find.text('An Chờ'), findsOneWidget);
  });

  testWidgets('an awaiting learner is asked for only once reviews are open',
      (tester) async {
    await _pump(tester, _examRepo());
    expect(find.text('CHẤM NGAY'), findsOneWidget);
  });

  testWidgets('before the start nobody is asked to be reviewed',
      (tester) async {
    await _pump(tester, _examRepo(),
        now: DateTime.parse('2026-03-04T11:29:59Z'));
    expect(find.text('CHẤM NGAY'), findsNothing);
  });

  testWidgets('a full class keeps the progress segments on a phone',
      (tester) async {
    final repo = FakeCoachAttendanceRepository()
      ..onDay = ((_) async => <CoachSession>[sampleSession('s1', exam: true)])
      ..onRoster = (_) async => <RosterMember>[
            for (var i = 0; i < 100; i++)
              sampleMember('$i',
                  status: SessionStatus.confirmedPass,
                  academy: i.isEven ? AcademyResult.pass : null),
          ];
    await _pump(tester, repo, tall: false);
    await _openResults(tester);
    expect(find.text('50/100'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('results tab (ATD-05, ATD-08)', () {
    testWidgets('a passed learner is locked, the others can be picked',
        (tester) async {
      await _pump(tester, _examRepo());
      await _openResults(tester);
      expect(find.descendant(of: _row('2'), matching: find.text('Không đạt')),
          findsNothing);
      expect(find.descendant(of: _row('2'), matching: find.text('ĐẠT')),
          findsOneWidget);
      expect(_row('4'), findsNothing);
      expect(
          find.text(
              '1 học viên chưa được đánh giá Đạt nên chưa có trong danh sách.'),
          findsOneWidget);
    });

    testWidgets('saves one pick after a confirmation and says the points',
        (tester) async {
      final repo = _examRepo();
      await _pump(tester, repo);
      await _openResults(tester);
      await _pick(tester, '1', 'Đạt');
      await _tap(tester, 'LƯU KẾT QUẢ (1)');
      expect(find.text('LƯU KẾT QUẢ?'), findsOneWidget);
      await _tap(tester, 'XÁC NHẬN');
      final (sessionId, entries) = repo.academyBulkCalls.single;
      expect(sessionId, 's1');
      expect(entries.map((e) => (e.memberId, e.passed, e.note)),
          <(String, bool, String?)>[('1', true, null)]);
      expect(find.text('Đã ghi Đạt: +70 DP, +25 Marks'), findsOneWidget);
      expect(find.text('LƯU KẾT QUẢ'), findsOneWidget);
      expect(repo.rosterCalls, 2);
    });

    testWidgets('saves several picks at once, with a retake', (tester) async {
      final repo = _examRepo();
      await _pump(tester, repo);
      await _openResults(tester);
      await _pick(tester, '1', 'Không đạt');
      await _pick(tester, '3', 'Đạt');
      await _tap(tester, 'LƯU KẾT QUẢ (2)');
      await _tap(tester, 'XÁC NHẬN');
      expect(repo.academyBulkCalls.single.$2.map((e) => (e.memberId, e.passed)),
          <(String, bool)>[('1', false), ('3', true)]);
      expect(find.text('Đã ghi 2 kết quả: 1 đạt, 1 không đạt'), findsOneWidget);
    });

    testWidgets('picking again takes it back; saving nothing is explained',
        (tester) async {
      final repo = _examRepo();
      await _pump(tester, repo);
      await _openResults(tester);
      await _pick(tester, '1', 'Đạt');
      await _pick(tester, '1', 'Đạt');
      await _tap(tester, 'LƯU KẾT QUẢ');
      expect(find.text('Chọn Đạt hoặc Không đạt cho ít nhất một học viên.'),
          findsOneWidget);
      expect(find.text('LƯU KẾT QUẢ?'), findsNothing);
      expect(repo.academyBulkCalls, isEmpty);
    });

    testWidgets('a note is offered after a pick, trimmed and counted',
        (tester) async {
      final repo = _examRepo();
      await _pump(tester, repo);
      await _openResults(tester);
      expect(find.text('THÊM GHI CHÚ'), findsNothing);
      await _pick(tester, '1', 'Đạt');
      await _tap(tester, 'THÊM GHI CHÚ');
      await tester.enterText(_field('Ghi chú của Coach'), '  Đòn chân tốt  ');
      await tester.pumpAndSettle();
      expect(find.text('16/500 ký tự'), findsOneWidget);
      await _tap(tester, 'LƯU KẾT QUẢ (1)');
      await _tap(tester, 'XÁC NHẬN');
      expect(repo.academyBulkCalls.single.$2.single.note, 'Đòn chân tốt');
    });

    testWidgets('picks and notes survive a visit to the other tab',
        (tester) async {
      await _pump(tester, _examRepo());
      await _openResults(tester);
      await _pick(tester, '1', 'Đạt');
      await _tap(tester, 'THÊM GHI CHÚ');
      await tester.enterText(_field('Ghi chú của Coach'), 'Giữ lại');
      await tester.pumpAndSettle();
      await _tap(tester, 'ĐIỂM DANH');
      expect(find.byType(AcademyResultsView), findsNothing);
      await _openResults(tester);
      expect(find.text('LƯU KẾT QUẢ (1)'), findsOneWidget);
      expect(find.text('Giữ lại'), findsOneWidget);
    });

    testWidgets('a refusal keeps the picks and says why', (tester) async {
      final repo = _examRepo()
        ..onAcademyMany = (_) async => throw const ApiException(
            code: 'SESSION_CANCELLED',
            message: 'Buổi tập đã bị huỷ',
            statusCode: 422);
      await _pump(tester, repo);
      await _openResults(tester);
      await _pick(tester, '1', 'Đạt');
      await _tap(tester, 'LƯU KẾT QUẢ (1)');
      await _tap(tester, 'XÁC NHẬN');
      expect(find.text('Buổi tập đã bị huỷ'), findsOneWidget);
      expect(find.text('LƯU KẾT QUẢ (1)'), findsOneWidget);
    });

    testWidgets('the button waits while saving', (tester) async {
      final pending = Completer<AcademyBulkOutcome>();
      final repo = _examRepo()..onAcademyMany = (_) => pending.future;
      await _pump(tester, repo);
      await _openResults(tester);
      await _pick(tester, '1', 'Đạt');
      await _tap(tester, 'LƯU KẾT QUẢ (1)');
      await tester.tap(find.text('XÁC NHẬN'));
      // The spinner never settles: pump the sheet's way out by hand.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final save = tester
          .widgetList<HvpButton>(find.byType(HvpButton))
          .singleWhere((button) => button.loading);
      expect(save.label, 'Đang xử lý…');
      expect(save.onPressed, isNull);
      expect(find.text('LƯU KẾT QUẢ?'), findsNothing);
      expect(repo.academyBulkCalls, hasLength(1));
      pending.complete(const AcademyBulkOutcome(<AcademyBulkItem>[]));
      await tester.pumpAndSettle();
    });

    testWidgets('names who was skipped and why', (tester) async {
      final repo = _examRepo()
        ..onAcademyMany = (_) async =>
            const AcademyBulkOutcome(<AcademyBulkItem>[
              AcademyBulkItem(
                memberId: '1',
                outcome:
                    AcademyOutcome(memberId: '1', result: AcademyResult.pass),
              ),
              AcademyBulkItem(memberId: '3', error: 'Học viên đã Đạt kiểm tra'),
            ]);
      await _pump(tester, repo);
      await _openResults(tester);
      await _pick(tester, '1', 'Đạt');
      await _pick(tester, '3', 'Đạt');
      await _tap(tester, 'LƯU KẾT QUẢ (2)');
      await _tap(tester, 'XÁC NHẬN');
      expect(find.text('ĐÃ GHI 1/2 KẾT QUẢ'), findsOneWidget);
      expect(find.text('Bỏ qua: Học viên đã Đạt kiểm tra'), findsOneWidget);
    });
  });

  group('attitude quota (ATD-04)', () {
    Future<void> openReview(
        WidgetTester tester, FakeCoachAttendanceRepository repo) async {
      await _pump(tester, repo);
      await _tap(tester, 'An Chờ');
    }

    FakeCoachAttendanceRepository regular() => FakeCoachAttendanceRepository()
      ..onDay = ((_) async => <CoachSession>[sampleSession('s1')])
      ..onRoster =
          (_) async => <RosterMember>[sampleMember('1', name: 'An Chờ')];

    testWidgets('shows what is left of the daily and monthly grants',
        (tester) async {
      final repo = regular();
      await openReview(tester, repo);
      expect(find.text('Còn 9/12 lượt hôm nay · 70/120 lượt tháng này'),
          findsOneWidget);
      expect(repo.quotaCalls, 1);
      final toggle = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(toggle.onChanged, isNotNull);
      await _tap(tester, 'Thưởng điểm thái độ');
      expect(find.text('Lý do thưởng *'), findsOneWidget);
    });

    testWidgets('with nothing left the switch is locked and says why',
        (tester) async {
      final repo = regular()
        ..quota = const AttitudeQuota(
          date: '2026-03-04',
          day: QuotaPart(limit: 12, used: 12, remaining: 0),
          month: QuotaPart(limit: 120, used: 50, remaining: 70),
        );
      await openReview(tester, repo);
      expect(find.textContaining('hết lượt thưởng điểm thái độ hôm nay'),
          findsOneWidget);
      final toggle = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(toggle.onChanged, isNull);
      expect(toggle.value, isFalse);
      // Tapping it does nothing: there is no reason to give.
      await tester.tap(find.byType(SwitchListTile), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Lý do thưởng *'), findsNothing);
    });

    testWidgets('an unknown quota does not lock the switch', (tester) async {
      final repo = regular();
      // The quota call fails: the form still works as before.
      final failing = _FailingQuota(repo);
      await _pump(tester, failing);
      await _tap(tester, 'An Chờ');
      final toggle = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(toggle.onChanged, isNotNull);
    });
  });
}

/// The same repository, but the quota cannot be read.
class _FailingQuota extends FakeCoachAttendanceRepository {
  _FailingQuota(FakeCoachAttendanceRepository base) {
    onDay = base.onDay;
    onRoster = base.onRoster;
  }

  @override
  Future<AttitudeQuota> attitudeQuota() async => throw const ApiException(
      code: 'INTERNAL_ERROR', message: 'Lỗi hệ thống', statusCode: 500);
}
