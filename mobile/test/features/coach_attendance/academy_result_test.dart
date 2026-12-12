import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/coach_attendance/domain/academy.dart';
import 'package:hvp_forging/features/coach_attendance/domain/coach_session.dart';
import 'package:hvp_forging/features/coach_attendance/domain/roster_member.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/coach_attendance_providers.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/screens/coach_session_screen.dart';
import 'package:hvp_forging/features/schedule/domain/schedule_models.dart';
import 'package:hvp_forging/features/schedule/presentation/providers/schedule_providers.dart';

import '../../helpers/test_harness.dart';
import 'fixtures.dart';

Future<void> _pump(WidgetTester tester, FakeCoachAttendanceRepository repo,
    {DateTime? now, ThemeMode theme = ThemeMode.dark}) async {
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
  await tester.pumpAndSettle();
}

/// An exam session with four learners in different states.
FakeCoachAttendanceRepository _examRepo({bool exam = true}) =>
    FakeCoachAttendanceRepository()
      ..onDay = ((_) async => <CoachSession>[sampleSession('s1', exam: exam)])
      ..onRoster = (_) async => <RosterMember>[
            sampleMember('1',
                name: 'An Chờ Kết Quả', status: SessionStatus.confirmedPass),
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

Finder _field(String label) => find.widgetWithText(TextFormField, label);

void main() {
  for (final theme in <ThemeMode>[ThemeMode.dark, ThemeMode.light]) {
    testWidgets('an exam session shows where each learner stands ($theme)',
        (tester) async {
      await _pump(tester, _examRepo(), theme: theme);
      expect(find.text('NHẬP KẾT QUẢ CẢ BUỔI'), findsOneWidget);
      for (final text in <String>[
        'CHỜ KẾT QUẢ KIỂM TRA',
        'KIỂM TRA: ĐẠT',
        'KIỂM TRA: KHÔNG ĐẠT',
        // Only the learner waiting for a result and the one who may retake.
        'GHI KẾT QUẢ KIỂM TRA',
        'SỬA KẾT QUẢ KIỂM TRA',
      ]) {
        await tester.scrollUntilVisible(find.text(text), 200);
        expect(find.text(text), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a regular session has no Academy controls', (tester) async {
    await _pump(tester, _examRepo(exam: false));
    expect(find.text('CHỜ KẾT QUẢ KIỂM TRA'), findsNothing);
    expect(find.text('GHI KẾT QUẢ KIỂM TRA'), findsNothing);
    expect(find.text('NHẬP KẾT QUẢ CẢ BUỔI'), findsNothing);
  });

  testWidgets('nothing is offered before the session starts', (tester) async {
    await _pump(tester, _examRepo(),
        now: DateTime.parse('2026-03-04T11:29:59Z'));
    expect(find.text('GHI KẾT QUẢ KIỂM TRA'), findsNothing);
    expect(find.text('NHẬP KẾT QUẢ CẢ BUỔI'), findsNothing);
  });

  testWidgets('no batch button when nobody can get a result', (tester) async {
    final repo = FakeCoachAttendanceRepository()
      ..onDay = ((_) async => <CoachSession>[sampleSession('s1', exam: true)])
      ..onRoster = (_) async => <RosterMember>[
            sampleMember('1',
                status: SessionStatus.confirmedPass,
                academy: AcademyResult.pass),
            sampleMember('2'),
          ];
    await _pump(tester, repo);
    expect(find.text('NHẬP KẾT QUẢ CẢ BUỔI'), findsNothing);
  });

  group('one learner (ATD-05)', () {
    testWidgets('needs a choice, then sends the result and the trimmed note',
        (tester) async {
      final repo = _examRepo();
      await _pump(tester, repo);
      await _tap(tester, 'GHI KẾT QUẢ KIỂM TRA');
      expect(find.text('KẾT QUẢ KIỂM TRA'), findsOneWidget);

      await _tap(tester, 'LƯU KẾT QUẢ');
      expect(find.text('Vui lòng chọn Đạt hoặc Không đạt.'), findsOneWidget);
      expect(repo.academyCalls, isEmpty);

      await _tap(tester, 'Đạt');
      await tester.enterText(_field('Ghi chú của Coach'), '  Đòn chân tốt  ');
      await _tap(tester, 'LƯU KẾT QUẢ');

      final (sessionId, memberId, input) = repo.academyCalls.single;
      expect((sessionId, memberId), ('s1', '1'));
      expect(input.passed, isTrue);
      expect(input.note, 'Đòn chân tốt');
      expect(find.text('Đã ghi Đạt: +70 DP, +25 Marks'), findsOneWidget);
      expect(find.text('KẾT QUẢ KIỂM TRA'), findsNothing);
      expect(repo.rosterCalls, 2);
    });

    testWidgets('a note left empty is not sent, so the stored one stays',
        (tester) async {
      final repo = _examRepo();
      await _pump(tester, repo);
      await _tap(tester, 'GHI KẾT QUẢ KIỂM TRA');
      await _tap(tester, 'Không đạt');
      await _tap(tester, 'LƯU KẾT QUẢ');
      expect(repo.academyCalls.single.$3.passed, isFalse);
      expect(repo.academyCalls.single.$3.note, isNull);
      expect(find.text('Đã ghi kết quả Không đạt'), findsOneWidget);
    });

    testWidgets('a learner who failed can be corrected', (tester) async {
      final repo = _examRepo();
      await _pump(tester, repo);
      await tester.scrollUntilVisible(find.text('SỬA KẾT QUẢ KIỂM TRA'), 200);
      await _tap(tester, 'SỬA KẾT QUẢ KIỂM TRA');
      // The earlier result is already picked.
      await _tap(tester, 'LƯU KẾT QUẢ');
      expect(repo.academyCalls.single.$2, '3');
      expect(repo.academyCalls.single.$3.passed, isFalse);
    });

    testWidgets('a refusal stays in the sheet with what was typed',
        (tester) async {
      final repo = _examRepo()
        ..onAcademy = (_, __) async => throw const ApiException(
            code: 'ACADEMY_NOT_CONFIRMED',
            message: 'Học viên chưa được xác nhận Đạt',
            statusCode: 422);
      await _pump(tester, repo);
      await _tap(tester, 'GHI KẾT QUẢ KIỂM TRA');
      await _tap(tester, 'Đạt');
      await tester.enterText(_field('Ghi chú của Coach'), 'Giữ lại');
      await _tap(tester, 'LƯU KẾT QUẢ');
      expect(find.text('Học viên chưa được xác nhận Đạt'), findsOneWidget);
      expect(find.text('KẾT QUẢ KIỂM TRA'), findsOneWidget);
      expect(find.text('Giữ lại'), findsOneWidget);
    });

    testWidgets('a warning is read in a sheet, not lost in a toast',
        (tester) async {
      final repo = _examRepo()
        ..onAcademy = (id, input) async => AcademyOutcome(
              memberId: id,
              result: AcademyResult.pass,
              warnings: const <String>['Hôm nay đã có buổi được tính.'],
            );
      await _pump(tester, repo);
      await _tap(tester, 'GHI KẾT QUẢ KIỂM TRA');
      await _tap(tester, 'Đạt');
      await _tap(tester, 'LƯU KẾT QUẢ');
      expect(find.text('Hôm nay đã có buổi được tính.'), findsOneWidget);
      expect(find.text('ĐÃ GHI KẾT QUẢ ĐẠT'), findsOneWidget);
    });
  });

  group('the whole session (ATD-08)', () {
    Future<void> openBatch(WidgetTester tester) =>
        _tap(tester, 'NHẬP KẾT QUẢ CẢ BUỔI');

    testWidgets('lists those who can get a result and sends the picks',
        (tester) async {
      final repo = _examRepo();
      await _pump(tester, repo);
      await openBatch(tester);
      expect(find.text('KẾT QUẢ CẢ BUỔI'), findsOneWidget);
      // The learner waiting and the one who failed; not the passed or unchecked.
      expect(find.text('An Chờ Kết Quả'), findsWidgets);
      expect(find.text('Chi Thi Lại'), findsWidgets);

      await _tap(tester, 'LƯU KẾT QUẢ (0)');
      expect(
          find.text('Chọn kết quả cho ít nhất một học viên.'), findsOneWidget);
      expect(repo.academyBulkCalls, isEmpty);

      // First learner of the sheet passes, the second fails.
      await tester.tap(find.text('Đạt').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Không đạt').last);
      await tester.pumpAndSettle();
      await _tap(tester, 'LƯU KẾT QUẢ (2)');
      expect(find.text('LƯU KẾT QUẢ?'), findsOneWidget);
      await _tap(tester, 'XÁC NHẬN');

      final (sessionId, entries) = repo.academyBulkCalls.single;
      expect(sessionId, 's1');
      expect(entries.map((e) => (e.memberId, e.passed)),
          <(String, bool)>[('1', true), ('3', false)]);
      expect(find.text('Đã ghi kết quả 2/2 học viên (1 đạt, 1 không đạt)'),
          findsOneWidget);
      expect(repo.rosterCalls, 2);
    });

    testWidgets('a learner who is not picked is not sent', (tester) async {
      final repo = _examRepo();
      await _pump(tester, repo);
      await openBatch(tester);
      await tester.tap(find.text('Đạt').first);
      await tester.pumpAndSettle();
      await _tap(tester, 'LƯU KẾT QUẢ (1)');
      await _tap(tester, 'XÁC NHẬN');
      expect(repo.academyBulkCalls.single.$2.map((e) => e.memberId),
          <String>['1']);
    });

    testWidgets('names who was skipped and why', (tester) async {
      final repo = _examRepo()
        ..onAcademyMany = (entries) async =>
            const AcademyBulkOutcome(<AcademyBulkItem>[
              AcademyBulkItem(
                memberId: '1',
                outcome:
                    AcademyOutcome(memberId: '1', result: AcademyResult.pass),
              ),
              AcademyBulkItem(memberId: '3', error: 'Học viên đã Đạt kiểm tra'),
            ]);
      await _pump(tester, repo);
      await openBatch(tester);
      await tester.tap(find.text('Đạt').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đạt').last);
      await tester.pumpAndSettle();
      await _tap(tester, 'LƯU KẾT QUẢ (2)');
      await _tap(tester, 'XÁC NHẬN');
      expect(find.text('Chi Thi Lại'), findsWidgets);
      expect(find.text('Bỏ qua: Học viên đã Đạt kiểm tra'), findsOneWidget);
    });

    testWidgets('a refusal keeps the picks in the sheet', (tester) async {
      final repo = _examRepo()
        ..onAcademyMany = (_) async => throw const ApiException(
            code: 'SESSION_CANCELLED',
            message: 'Buổi tập đã bị huỷ',
            statusCode: 422);
      await _pump(tester, repo);
      await openBatch(tester);
      await tester.tap(find.text('Đạt').first);
      await tester.pumpAndSettle();
      await _tap(tester, 'LƯU KẾT QUẢ (1)');
      await _tap(tester, 'XÁC NHẬN');
      expect(find.text('Buổi tập đã bị huỷ'), findsOneWidget);
      expect(find.text('LƯU KẾT QUẢ (1)'), findsOneWidget);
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
