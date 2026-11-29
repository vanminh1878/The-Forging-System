import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/widgets/empty_state.dart';
import 'package:hvp_forging/core/widgets/error_state.dart';
import 'package:hvp_forging/core/widgets/shimmer_box.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/coach_attendance/domain/coach_session.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/coach_attendance_providers.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/screens/coach_today_view.dart';
import 'package:hvp_forging/features/schedule/presentation/providers/schedule_providers.dart';

import '../../helpers/test_harness.dart';
import 'fixtures.dart';

Future<void> _pump(WidgetTester tester, FakeCoachAttendanceRepository repo,
    {ThemeMode theme = ThemeMode.dark}) async {
  await pumpHvp(
    tester,
    const Scaffold(body: CoachTodayView()),
    themeMode: theme,
    overrides: <Override>[
      coachAttendanceRepositoryProvider.overrideWithValue(repo),
      scheduleTodayProvider.overrideWithValue(coachToday),
      currentUserIdProvider.overrideWithValue('coach1'),
    ],
  );
}

void main() {
  testWidgets('shows a shimmer while loading and asks for today',
      (tester) async {
    final repo = FakeCoachAttendanceRepository()
      ..onDay = (_) => Completer<List<CoachSession>>().future;
    await _pump(tester, repo);
    await tester.pump();
    expect(find.byType(ShimmerList), findsOneWidget);
    expect(repo.days, <DateTime>[coachToday]);
  });

  testWidgets('a day without sessions offers to reload', (tester) async {
    final repo = FakeCoachAttendanceRepository();
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.byType(EmptyState), findsOneWidget);
    await tester.tap(find.text('TẢI LẠI'));
    await tester.pumpAndSettle();
    expect(repo.days, hasLength(2));
  });

  testWidgets('the error state retries', (tester) async {
    var calls = 0;
    final repo = FakeCoachAttendanceRepository()
      ..onDay = (_) async {
        if (++calls == 1) {
          throw const ApiException(
              code: 'X', message: 'Lỗi mạng', statusCode: 500);
        }
        return <CoachSession>[sampleSession('s1')];
      };
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.byType(ErrorState), findsOneWidget);
    await tester.tap(find.text('THỬ LẠI'));
    await tester.pumpAndSettle();
    expect(find.text('Boxing tối'), findsOneWidget);
  });

  for (final theme in <ThemeMode>[ThemeMode.dark, ThemeMode.light]) {
    testWidgets('cards show time, lesson, progress and what is left ($theme)',
        (tester) async {
      final repo = FakeCoachAttendanceRepository()
        ..onDay = (_) async => <CoachSession>[
              sampleSession('s1'),
              sampleSession('s2',
                  title: 'Sáng sớm', registered: 4, reviewed: 4, exam: true),
              sampleSession('s3', title: 'Bị huỷ', cancelled: true),
            ];
      await _pump(tester, repo, theme: theme);
      await tester.pumpAndSettle();
      expect(find.text('Thứ Tư · 04/03'), findsOneWidget);
      expect(find.text('Còn 9 học viên chờ đánh giá'), findsOneWidget);
      expect(find.text('2 buổi · 16 học viên'), findsOneWidget);
      expect(find.text('18:30–19:30'), findsWidgets);
      expect(find.text('3/12'), findsOneWidget);
      expect(find.text('Còn 9 học viên chưa đánh giá · 9 đã check-in'),
          findsOneWidget);
      await tester.scrollUntilVisible(find.text('Bị huỷ'), 200);
      expect(find.text('Đã đánh giá xong 4 học viên'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Buổi tập đã bị huỷ'), 200);
      expect(tester.takeException(), isNull);
    });
  }
}
