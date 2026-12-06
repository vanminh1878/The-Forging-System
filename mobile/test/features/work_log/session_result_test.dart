import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/schedule/domain/schedule_models.dart';
import 'package:hvp_forging/features/schedule/presentation/providers/schedule_providers.dart';
import 'package:hvp_forging/features/schedule/presentation/screens/session_detail_screen.dart';
import 'package:hvp_forging/features/work_log/domain/work_log.dart';
import 'package:hvp_forging/features/work_log/presentation/widgets/work_log_card.dart';
import 'package:hvp_forging/features/work_log/presentation/work_log_providers.dart';

import '../../helpers/test_harness.dart';
import '../schedule/fixtures.dart';
import 'fixtures.dart';

SessionDetail _detail(String id, SessionStatus status) => SessionDetail(
      item: ScheduleItem(
        sessionId: id,
        title: 'Boxing tối',
        sessionType: SessionType.group,
        isExam: false,
        startsAt: DateTime.utc(2026, 3, 4, 11, 30),
        endsAt: DateTime.utc(2026, 3, 4, 12, 30),
        date: '2026-03-04',
        isToday: false,
        branchName: 'The Corner',
        status: status,
      ),
    );

Future<void> _pumpDetail(
  WidgetTester tester,
  FakeWorkLogRepository workLog, {
  SessionStatus status = SessionStatus.confirmedPass,
  ThemeMode theme = ThemeMode.dark,
}) async {
  await pumpHvp(
    tester,
    const SessionDetailScreen(sessionId: 's1'),
    themeMode: theme,
    overrides: <Override>[
      scheduleRepositoryProvider.overrideWithValue(FakeScheduleRepository()
        ..onSession = (id) async => _detail(id, status)),
      workLogRepositoryProvider.overrideWithValue(workLog),
      currentUserIdProvider.overrideWithValue('u1'),
    ],
  );
  await tester.pumpAndSettle();
}

FakeWorkLogRepository _log(List<WorkLogEntry> entries) =>
    FakeWorkLogRepository()..onFetch = (_) async => WorkLogPage(items: entries);

void main() {
  for (final theme in <ThemeMode>[ThemeMode.dark, ThemeMode.light]) {
    testWidgets('the session screen shows the result and coach note ($theme)',
        (tester) async {
      final workLog = _log(<WorkLogEntry>[
        sampleEntry('9', note: 'Của buổi khác'),
        sampleEntry('1', attitude: 'Chủ động', note: 'Thủ tốt, giữ cằm'),
      ]);
      await _pumpDetail(tester, workLog, theme: theme);
      await tester.scrollUntilVisible(find.text('Thủ tốt, giữ cằm'), 200);
      expect(find.text('KẾT QUẢ BUỔI TẬP'), findsOneWidget);
      expect(find.text('Bạn đã hoàn thành buổi tập.'), findsOneWidget);
      expect(find.text('+60 DP · +10 Marks'), findsOneWidget);
      expect(find.text('Mức hoàn thành'), findsOneWidget);
      expect(find.text('90%'), findsOneWidget);
      expect(find.text('ĐIỂM THÁI ĐỘ: CHỦ ĐỘNG'), findsOneWidget);
      expect(find.text('Của buổi khác'), findsNothing);
      // Only that day is asked for.
      expect(
        workLog.calls.single,
        WorkLogQuery(
            from: DateTime.utc(2026, 3, 4), to: DateTime.utc(2026, 3, 4)),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a session without a record shows no result card',
      (tester) async {
    await _pumpDetail(tester, _log(<WorkLogEntry>[]),
        status: SessionStatus.absent);
    expect(find.text('KẾT QUẢ BUỔI TẬP'), findsNothing);
  });

  testWidgets('an upcoming session does not ask for a result', (tester) async {
    final workLog = _log(<WorkLogEntry>[]);
    await _pumpDetail(tester, workLog, status: SessionStatus.upcoming);
    expect(workLog.calls, isEmpty);
  });

  testWidgets('a failed load can be retried without leaving the session',
      (tester) async {
    var calls = 0;
    final workLog = FakeWorkLogRepository()
      ..onFetch = (_) async {
        if (++calls == 1) {
          throw const ApiException(
              code: 'X', message: 'Lỗi mạng', statusCode: 500);
        }
        return WorkLogPage(items: <WorkLogEntry>[sampleEntry('1')]);
      };
    await _pumpDetail(tester, workLog);
    final retry = find.text('TẢI LẠI KẾT QUẢ');
    await tester.scrollUntilVisible(retry, 200);
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('KẾT QUẢ BUỔI TẬP'), findsOneWidget);
  });

  testWidgets('a work log card shows completion and the note', (tester) async {
    await pumpHvp(
      tester,
      Scaffold(
        body: ListView(children: <Widget>[
          WorkLogCard(
              entry: sampleEntry('1',
                  status: SessionStatus.confirmedFail,
                  percent: 40,
                  dp: 0,
                  marks: 0,
                  note: 'Cần cố gắng')),
        ]),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('CHƯA ĐẠT'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('Cần cố gắng'), findsOneWidget);
  });

  test('the summary names the completion status', () {
    String of(SessionStatus status, {int dp = 0}) =>
        resultSummary(sampleEntry('1', status: status, dp: dp));
    expect(
        of(SessionStatus.confirmedPass, dp: 55), 'Bạn đã hoàn thành buổi tập.');
    expect(of(SessionStatus.confirmedPass), contains('không phát sinh điểm'));
    expect(of(SessionStatus.confirmedFail), contains('Chưa đạt ngưỡng'));
    expect(of(SessionStatus.absent), contains('vắng mặt'));
    expect(of(SessionStatus.awaitingCoach), contains('Đang chờ Coach'));
  });
}
