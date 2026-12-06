import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/widgets/hvp_button.dart';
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

/// 19:00 in Vietnam: the 18:30 session has started.
final DateTime _during = DateTime.parse('2026-03-04T12:00:00Z');

Future<void> _pump(WidgetTester tester, FakeCoachAttendanceRepository repo,
    {DateTime? now}) async {
  await pumpHvp(
    tester,
    const CoachSessionScreen(sessionId: 's1', date: '2026-03-04'),
    overrides: <Override>[
      coachAttendanceRepositoryProvider.overrideWithValue(repo),
      scheduleTodayProvider.overrideWithValue(coachToday),
      currentUserIdProvider.overrideWithValue('coach1'),
      coachClockProvider.overrideWithValue(() => now ?? _during),
    ],
  );
  await tester.pumpAndSettle();
}

FakeCoachAttendanceRepository _repo({bool cancelled = false}) =>
    FakeCoachAttendanceRepository()
      ..onDay = ((_) async =>
          <CoachSession>[sampleSession('s1', cancelled: cancelled)])
      ..onRoster = (_) async => <RosterMember>[
            sampleMember('1', name: 'An Chờ'),
            sampleMember('2',
                name: 'Bình Đạt', status: SessionStatus.confirmedPass),
            sampleMember('3',
                name: 'Chi Chưa',
                status: SessionStatus.upcoming,
                checkedIn: false),
          ];

Future<void> _tap(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Selects every waiting learner and opens the form.
Future<void> _openForm(WidgetTester tester) async {
  await _tap(tester, 'CHỌN NHIỀU');
  await _tap(tester, 'CHỌN CHƯA ĐÁNH GIÁ');
  await _tap(tester, 'ĐÁNH GIÁ 2 HỌC VIÊN');
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

void main() {
  testWidgets('selecting counts only the learners who can be reviewed',
      (tester) async {
    await _pump(tester, _repo());
    await _tap(tester, 'CHỌN NHIỀU');
    expect(find.text('ĐÁNH GIÁ 0 HỌC VIÊN'), findsOneWidget);
    expect(
        tester
            .widget<HvpButton>(
                find.widgetWithText(HvpButton, 'ĐÁNH GIÁ 0 HỌC VIÊN'))
            .onPressed,
        isNull);
    await _tap(tester, 'An Chờ');
    expect(find.text('ĐÁNH GIÁ 1 HỌC VIÊN'), findsOneWidget);
    // A passed learner cannot be picked.
    await _tap(tester, 'Bình Đạt');
    expect(find.text('ĐÁNH GIÁ 1 HỌC VIÊN'), findsOneWidget);
    await _tap(tester, 'XONG');
    expect(find.byType(Checkbox), findsNothing);
  });

  testWidgets('a session that has not started cannot be reviewed',
      (tester) async {
    await _pump(tester, _repo(), now: DateTime.parse('2026-03-04T11:29:00Z'));
    expect(find.textContaining('từ giờ bắt đầu buổi (18:30)'), findsOneWidget);
    expect(find.text('CHỌN NHIỀU'), findsNothing);
  });

  testWidgets('a cancelled session cannot be reviewed', (tester) async {
    await _pump(tester, _repo(cancelled: true));
    expect(find.textContaining('đã bị huỷ'), findsOneWidget);
    expect(find.text('CHỌN NHIỀU'), findsNothing);
  });

  testWidgets('confirms a pass for the selection after asking', (tester) async {
    final repo = _repo();
    await _pump(tester, repo);
    await _openForm(tester);
    expect(find.textContaining('1 học viên chưa check-in sẽ bị bỏ qua'),
        findsOneWidget);
    await tester.enterText(_field('% hoàn thành *'), '85');
    await _tap(tester, 'LƯU ĐÁNH GIÁ');
    expect(find.textContaining('không chấm lại được'), findsWidgets);
    await _tap(tester, 'XÁC NHẬN');

    final (sessionId, ids, input) = repo.bulkCalls.single;
    expect(sessionId, 's1');
    expect(ids, <String>['1', '3']);
    expect(input.present, isTrue);
    expect(input.completionPercent, 85);
    expect(input.attitudeReason, isNull);
    expect(input.note, isNull);
    expect(find.text('Đã đánh giá 2/2 học viên'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
    expect(repo.rosterCalls, 2);
  });

  testWidgets('cancelling the question sends nothing', (tester) async {
    final repo = _repo();
    await _pump(tester, repo);
    await _openForm(tester);
    await _tap(tester, 'Vắng mặt');
    expect(_field('% hoàn thành *'), findsNothing);
    await _tap(tester, 'LƯU ĐÁNH GIÁ');
    await _tap(tester, 'HUỶ');
    expect(repo.bulkCalls, isEmpty);
  });

  testWidgets('the form checks the percent and the attitude reason',
      (tester) async {
    final repo = _repo();
    await _pump(tester, repo);
    await _openForm(tester);
    await _tap(tester, 'LƯU ĐÁNH GIÁ');
    expect(find.text(percentError), findsOneWidget);
    await tester.enterText(_field('% hoàn thành *'), '101');
    await tester.pumpAndSettle();
    expect(find.text(percentError), findsOneWidget);
    await tester.enterText(_field('% hoàn thành *'), 'ab100');
    await tester.pumpAndSettle();
    expect(find.text(percentError), findsNothing);

    await _tap(tester, 'Thưởng điểm thái độ');
    await _tap(tester, 'LƯU ĐÁNH GIÁ');
    expect(find.text(reasonError), findsOneWidget);
    expect(repo.bulkCalls, isEmpty);

    await _tap(tester, 'Chủ động');
    await tester.enterText(_field('Ghi chú của Coach'), '  Buổi tốt  ');
    await _tap(tester, 'LƯU ĐÁNH GIÁ');
    await _tap(tester, 'XÁC NHẬN');
    final input = repo.bulkCalls.single.$3;
    expect(input.completionPercent, 100);
    expect(input.attitudeReason, 'Chủ động');
    expect(input.note, 'Buổi tốt');
  });

  testWidgets('names who was skipped and why', (tester) async {
    final repo = _repo()
      ..onReviewMany = (ids, _) async => const BulkOutcome(<BulkItem>[
            BulkItem(
              memberId: '1',
              outcome: ReviewOutcome(
                memberId: '1',
                status: SessionStatus.confirmedPass,
                warnings: <String>['Bạn đã hết lượt trao điểm thái độ.'],
              ),
            ),
            BulkItem(memberId: '3', error: 'Học viên chưa check-in.'),
          ]);
    await _pump(tester, repo);
    await _openForm(tester);
    await tester.enterText(_field('% hoàn thành *'), '90');
    await _tap(tester, 'LƯU ĐÁNH GIÁ');
    await _tap(tester, 'XÁC NHẬN');
    expect(find.text('ĐÃ ĐÁNH GIÁ 1/2 HỌC VIÊN'), findsOneWidget);
    expect(find.text('Bỏ qua: Học viên chưa check-in.'), findsOneWidget);
    expect(find.text('Bạn đã hết lượt trao điểm thái độ.'), findsOneWidget);
    await _tap(tester, 'ĐÓNG');
    expect(find.text('ĐÃ ĐÁNH GIÁ 1/2 HỌC VIÊN'), findsNothing);
  });

  testWidgets('a refusal keeps the form and what was typed', (tester) async {
    final pending = Completer<BulkOutcome>();
    final repo = _repo()..onReviewMany = (_, __) => pending.future;
    await _pump(tester, repo);
    await _openForm(tester);
    await tester.enterText(_field('% hoàn thành *'), '75');
    await _tap(tester, 'LƯU ĐÁNH GIÁ');
    await tester.ensureVisible(find.text('XÁC NHẬN'));
    await tester.tap(find.text('XÁC NHẬN'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    // While saving, the button is off.
    expect(find.text('ĐANG XỬ LÝ…'), findsOneWidget);
    expect(
        tester
            .widget<HvpButton>(find.widgetWithText(HvpButton, 'ĐANG XỬ LÝ…'))
            .onPressed,
        isNull);
    pending.completeError(const ApiException(
        code: 'SESSION_CANCELLED',
        message: 'Buổi tập đã bị huỷ nên không chấm được.',
        statusCode: 422));
    await tester.pumpAndSettle();
    expect(
        find.text('Buổi tập đã bị huỷ nên không chấm được.'), findsOneWidget);
    expect(find.text('75'), findsOneWidget);
  });

  test('reviewMany posts the selection and reads each result', () async {
    final adapter = ScriptedAdapter((_) => okEnvelope(<String, dynamic>{
          'results': <Object>[
            <String, dynamic>{
              'memberId': 'a',
              'outcome': 'REVIEWED',
              'review': <String, dynamic>{
                'memberId': 'a',
                'status': 'CONFIRMED_PASS',
                'dpAwarded': 60,
                'marksAwarded': 10,
                'attitudeGranted': true,
                'warnings': <Object>[
                  <String, dynamic>{'code': 'X', 'message': 'Chú ý'}
                ],
              },
            },
            <String, dynamic>{
              'memberId': 'b',
              'outcome': 'SKIPPED',
              'error': <String, dynamic>{'code': 'Y', 'message': 'Không được'},
            },
          ],
        }));
    final repo = CoachAttendanceRepositoryImpl(CoachAttendanceApi(ApiClient(
        Dio(BaseOptions(baseUrl: 'http://test/api/v1'))
          ..httpClientAdapter = adapter)));
    final outcome = await repo.reviewMany('s1', <String>['a', 'b'],
        const ReviewInput.present(completionPercent: 80, attitudeReason: 'x'));
    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/coach/sessions/s1/attendances/bulk');
    expect(request.data, <String, dynamic>{
      'memberIds': <String>['a', 'b'],
      'present': true,
      'completionPercent': 80,
      'attitude': true,
      'attitudeReason': 'x',
    });
    expect((outcome.reviewed, outcome.skipped), (1, 1));
    expect(outcome.items.first.outcome!.dpAwarded, 60);
    expect(outcome.items.first.outcome!.warnings, <String>['Chú ý']);
    expect(outcome.items.last.error, 'Không được');

    await repo.reviewMany(
        's1', <String>['a'], const ReviewInput.absent(note: ''));
    expect(adapter.requests.last.data, <String, dynamic>{
      'memberIds': <String>['a'],
      'present': false,
      'note': '',
    });
  });

  test('review blocks and percent parsing', () {
    final s = sampleSession('s');
    expect(reviewBlockOf(null, _during), isNull);
    expect(reviewBlockOf(s, s.startsAt), isNull);
    expect(reviewBlockOf(s, s.startsAt.subtract(const Duration(seconds: 1))),
        ReviewBlock.notStarted);
    expect(reviewBlockOf(sampleSession('c', cancelled: true), _during),
        ReviewBlock.cancelled);
    expect(<int?>[
      for (final v in <String>['', ' 0 ', '100', '101', '-1', '7.5', 'a'])
        parsePercent(v)
    ], <int?>[
      null,
      0,
      100,
      null,
      null,
      null,
      null
    ]);
  });
}
