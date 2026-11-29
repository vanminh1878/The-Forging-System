import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/widgets/empty_state.dart';
import 'package:hvp_forging/core/widgets/error_state.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/coach_attendance/domain/coach_session.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/coach_attendance_providers.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/screens/coach_today_tab.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/screens/coach_week_view.dart';
import 'package:hvp_forging/features/schedule/presentation/providers/schedule_providers.dart';

import '../../helpers/test_harness.dart';
import 'fixtures.dart';

Future<void> _pump(WidgetTester tester, FakeCoachAttendanceRepository repo,
    {Widget child = const CoachWeekView()}) async {
  await pumpHvp(
    tester,
    Scaffold(body: child),
    overrides: <Override>[
      coachAttendanceRepositoryProvider.overrideWithValue(repo),
      scheduleTodayProvider.overrideWithValue(coachToday),
      currentUserIdProvider.overrideWithValue('coach1'),
    ],
  );
}

FakeCoachAttendanceRepository _week() => FakeCoachAttendanceRepository()
  ..onWeek = (monday) async => monday == DateTime.utc(2026, 3, 2)
      ? <CoachSession>[
          sampleSession('wed', title: 'Buổi thứ Tư'),
          sampleSession('fri',
              title: 'Buổi thứ Sáu', date: '2026-03-06', registered: 3),
          sampleSession('off',
              title: 'Đã huỷ', date: '2026-03-06', cancelled: true),
        ]
      : <CoachSession>[];

void main() {
  testWidgets('opens on today and counts the sessions of each day',
      (tester) async {
    final repo = _week();
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(repo.weeks, <DateTime>[DateTime.utc(2026, 3, 2)]);
    expect(find.text('02/03 – 08/03'), findsOneWidget);
    expect(find.text('THỨ TƯ 04/03'), findsOneWidget);
    expect(find.text('Buổi thứ Tư'), findsOneWidget);
    expect(find.text('Buổi thứ Sáu'), findsNothing);
    // The cancelled session is not counted.
    expect(find.text('1 buổi'), findsNWidgets(2));
    expect(find.text('2 buổi · 15 lượt học viên trong tuần'), findsOneWidget);
  });

  testWidgets('picking a weekday shows its sessions without reloading',
      (tester) async {
    final repo = _week();
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    await tester.tap(find.text('6'));
    await tester.pumpAndSettle();
    expect(find.text('THỨ SÁU 06/03'), findsOneWidget);
    expect(find.text('Buổi thứ Sáu'), findsOneWidget);
    expect(find.text('Buổi thứ Tư'), findsNothing);
    expect(repo.weeks, hasLength(1));
  });

  testWidgets('moving a week keeps the weekday and today comes back',
      (tester) async {
    final repo = _week();
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sau'));
    await tester.pumpAndSettle();
    expect(repo.weeks.last, DateTime.utc(2026, 3, 9));
    expect(find.text('THỨ TƯ 11/03'), findsOneWidget);
    expect(find.byType(EmptyState), findsOneWidget);
    await tester.ensureVisible(find.text('VỀ HÔM NAY'));
    await tester.tap(find.text('VỀ HÔM NAY'));
    await tester.pumpAndSettle();
    expect(find.text('Buổi thứ Tư'), findsOneWidget);

    await tester.tap(find.byTooltip('Trước'));
    await tester.pumpAndSettle();
    expect(repo.weeks.last, DateTime.utc(2026, 2, 23));
  });

  testWidgets('the error keeps the week bar and retries', (tester) async {
    var calls = 0;
    final repo = FakeCoachAttendanceRepository()
      ..onWeek = (_) async {
        if (++calls == 1) {
          throw const ApiException(
              code: 'X', message: 'Lỗi mạng', statusCode: 500);
        }
        return <CoachSession>[sampleSession('wed')];
      };
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.byType(ErrorState), findsOneWidget);
    expect(find.text('02/03 – 08/03'), findsOneWidget);
    await tester.ensureVisible(find.text('THỬ LẠI'));
    await tester.tap(find.text('THỬ LẠI'));
    await tester.pumpAndSettle();
    expect(find.text('Boxing tối'), findsOneWidget);
  });

  testWidgets('the tab switches between today and the week', (tester) async {
    final repo = _week()
      ..onDay = (_) async => <CoachSession>[sampleSession('t', title: 'Nay')];
    await _pump(tester, repo, child: const CoachTodayTab());
    await tester.pumpAndSettle();
    expect(find.text('Nay'), findsOneWidget);
    await tester.tap(find.text('LỊCH TUẦN'));
    await tester.pumpAndSettle();
    expect(find.text('Buổi thứ Tư'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
