import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/coach_attendance/data/coach_attendance_api.dart';
import 'package:hvp_forging/features/coach_attendance/data/coach_attendance_repository_impl.dart';
import 'package:hvp_forging/features/coach_attendance/domain/coach_session.dart';
import 'package:hvp_forging/features/coach_attendance/domain/review.dart';
import 'package:hvp_forging/features/coach_attendance/domain/roster_member.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/coach_attendance_providers.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/screens/coach_session_screen.dart';
import 'package:hvp_forging/features/schedule/domain/schedule_models.dart';
import 'package:hvp_forging/features/schedule/presentation/providers/schedule_providers.dart';

import '../../helpers/scripted_adapter.dart';
import '../../helpers/test_harness.dart';
import 'fixtures.dart';

Future<void> _pump(WidgetTester tester, FakeCoachAttendanceRepository repo,
    {DateTime? now}) async {
  await pumpHvp(
    tester,
    const CoachSessionScreen(sessionId: 's1', date: '2026-03-04'),
    overrides: <Override>[
      coachAttendanceRepositoryProvider.overrideWithValue(repo),
      scheduleTodayProvider.overrideWithValue(coachToday),
      currentUserIdProvider.overrideWithValue('coach1'),
      coachClockProvider.overrideWithValue(
          () => now ?? DateTime.parse('2026-03-04T12:00:00Z')),
    ],
  );
  await tester.pumpAndSettle();
}

FakeCoachAttendanceRepository _repo(RosterMember member) =>
    FakeCoachAttendanceRepository()
      ..onDay = ((_) async => <CoachSession>[sampleSession('s1')])
      ..onRoster = (_) async => <RosterMember>[member];

Future<void> _tap(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

void main() {
  testWidgets('evaluates one learner and reports the points', (tester) async {
    final repo = _repo(sampleMember('1', name: 'An Chờ'));
    await _pump(tester, repo);
    await _tap(tester, 'An Chờ');
    expect(find.text('ĐÁNH GIÁ HỌC VIÊN'), findsOneWidget);
    await tester.enterText(_field('% hoàn thành *'), '80');
    await _tap(tester, 'LƯU ĐÁNH GIÁ');

    final (sessionId, memberId, input) = repo.reviewCalls.single;
    expect((sessionId, memberId), ('s1', '1'));
    expect(input.present, isTrue);
    expect(input.completionPercent, 80);
    expect(input.note, isNull);
    expect(find.text('Đã xác nhận Đạt: +55 DP, +5 Marks'), findsOneWidget);
    expect(find.text('ĐÁNH GIÁ HỌC VIÊN'), findsNothing);
    expect(repo.rosterCalls, 2);
  });

  testWidgets('a failed review opens with what was recorded', (tester) async {
    final repo = _repo(sampleMember('1',
        name: 'An',
        status: SessionStatus.confirmedFail,
        percent: 40,
        note: 'Cần cố gắng'))
      ..onReview = (id, _) async => ReviewOutcome(
          memberId: id, status: SessionStatus.absent, sessionRefunded: true);
    await _pump(tester, repo);
    await _tap(tester, 'An');
    expect(find.widgetWithText(TextFormField, '40'), findsOneWidget);
    await _tap(tester, 'Vắng mặt');
    await tester.enterText(_field('Ghi chú của Coach'), '   ');
    await _tap(tester, 'LƯU ĐÁNH GIÁ');
    final input = repo.reviewCalls.single.$3;
    expect(input.present, isFalse);
    expect(input.completionPercent, isNull);
    // Emptied on purpose: the note is cleared.
    expect(input.note, '');
    expect(find.text('Đã đánh dấu vắng và hoàn 1 lượt tập'), findsOneWidget);
  });

  testWidgets('without a check-in only "absent" is possible', (tester) async {
    final repo = _repo(sampleMember('1',
        name: 'Chi', status: SessionStatus.upcoming, checkedIn: false))
      ..onReview = (id, _) async =>
          ReviewOutcome(memberId: id, status: SessionStatus.absent);
    await _pump(tester, repo);
    await _tap(tester, 'Chi');
    expect(find.textContaining('chỉ chấm được vắng'), findsOneWidget);
    expect(find.text('Có mặt'), findsNothing);
    expect(_field('% hoàn thành *'), findsNothing);
    await _tap(tester, 'LƯU ĐÁNH GIÁ');
    expect(repo.reviewCalls.single.$3.present, isFalse);
    expect(find.text('Đã đánh dấu vắng'), findsOneWidget);
  });

  testWidgets('warnings are shown until the coach closes them', (tester) async {
    final repo = _repo(sampleMember('1', name: 'An'))
      ..onReview = (id, _) async => ReviewOutcome(
            memberId: id,
            status: SessionStatus.confirmedPass,
            warnings: const <String>['Học viên đã có 1 buổi được tính.'],
          );
    await _pump(tester, repo);
    await _tap(tester, 'An');
    await tester.enterText(_field('% hoàn thành *'), '100');
    await _tap(tester, 'LƯU ĐÁNH GIÁ');
    expect(find.text('Học viên đã có 1 buổi được tính.'), findsOneWidget);
    await _tap(tester, 'ĐÓNG');
    expect(find.text('Học viên đã có 1 buổi được tính.'), findsNothing);
  });

  testWidgets('a passed learner only gets the note edited', (tester) async {
    final repo = _repo(sampleMember('2',
        name: 'Bình',
        status: SessionStatus.confirmedPass,
        percent: 90,
        dp: 55,
        note: 'Tốt'));
    await _pump(tester, repo);
    await _tap(tester, 'Bình');
    expect(find.text('GHI CHÚ CỦA COACH'), findsOneWidget);
    expect(find.textContaining('Hoàn thành 90% · +55 DP'), findsWidgets);
    expect(_field('% hoàn thành *'), findsNothing);
    await tester.enterText(_field('Ghi chú của Coach'), '  Rất tốt 👊 ');
    await _tap(tester, 'LƯU GHI CHÚ');
    expect(repo.noteCalls.single, ('s1', '2', 'Rất tốt 👊'));
    expect(repo.reviewCalls, isEmpty);
    expect(find.text('Đã lưu ghi chú'), findsOneWidget);
  });

  testWidgets('a refusal stays in the sheet with the typed values',
      (tester) async {
    final repo = _repo(sampleMember('1', name: 'An'))
      ..onReview = (_, __) async => throw const ApiException(
          code: 'MEMBERSHIP_NOT_USABLE',
          message: 'Không trừ lại được lượt tập.',
          statusCode: 422);
    await _pump(tester, repo);
    await _tap(tester, 'An');
    await tester.enterText(_field('% hoàn thành *'), '77');
    await _tap(tester, 'LƯU ĐÁNH GIÁ');
    expect(find.text('Không trừ lại được lượt tập.'), findsOneWidget);
    expect(find.text('77'), findsOneWidget);
    expect(repo.rosterCalls, 1);
  });

  testWidgets('nothing opens before the session starts', (tester) async {
    await _pump(tester, _repo(sampleMember('1', name: 'An')),
        now: DateTime.parse('2026-03-04T10:00:00Z'));
    await _tap(tester, 'An');
    expect(find.text('ĐÁNH GIÁ HỌC VIÊN'), findsNothing);
  });

  test('review and saveNote call the learner endpoints', () async {
    final adapter = ScriptedAdapter((_) => okEnvelope(<String, dynamic>{
          'memberId': 'm1',
          'status': 'CONFIRMED_FAIL',
          'dpAwarded': 0,
          'warnings': <Object>[],
        }));
    final repo = CoachAttendanceRepositoryImpl(CoachAttendanceApi(ApiClient(
        Dio(BaseOptions(baseUrl: 'http://test/api/v1'))
          ..httpClientAdapter = adapter)));
    final outcome = await repo.review('s1', 'm1',
        const ReviewInput.present(completionPercent: 10, note: 'a'));
    expect(outcome.status, SessionStatus.confirmedFail);
    expect(adapter.requests.last.method, 'PUT');
    expect(adapter.requests.last.path, '/coach/sessions/s1/attendances/m1');
    expect(adapter.requests.last.data, <String, dynamic>{
      'present': true,
      'completionPercent': 10,
      'note': 'a',
    });

    await repo.saveNote('s1', 'm1', '');
    expect(
        adapter.requests.last.path, '/coach/sessions/s1/attendances/m1/note');
    expect(adapter.requests.last.data, <String, dynamic>{'note': ''});
  });
}
