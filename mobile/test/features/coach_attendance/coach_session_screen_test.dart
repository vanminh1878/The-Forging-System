import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hvp_forging/app/route_paths.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/widgets/empty_state.dart';
import 'package:hvp_forging/core/widgets/error_state.dart';
import 'package:hvp_forging/core/widgets/shimmer_box.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/coach_attendance/domain/coach_session.dart';
import 'package:hvp_forging/features/coach_attendance/domain/roster_member.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/coach_attendance_providers.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/screens/coach_session_screen.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/screens/coach_today_view.dart';
import 'package:hvp_forging/features/schedule/domain/schedule_models.dart';
import 'package:hvp_forging/features/schedule/presentation/providers/schedule_providers.dart';

import '../../helpers/test_harness.dart';
import 'fixtures.dart';

List<Override> _overrides(FakeCoachAttendanceRepository repo) => <Override>[
      coachAttendanceRepositoryProvider.overrideWithValue(repo),
      scheduleTodayProvider.overrideWithValue(coachToday),
      currentUserIdProvider.overrideWithValue('coach1'),
    ];

Future<void> _pump(WidgetTester tester, FakeCoachAttendanceRepository repo,
    {String? date = '2026-03-04', ThemeMode theme = ThemeMode.dark}) async {
  await pumpHvp(
    tester,
    CoachSessionScreen(sessionId: 's1', date: date),
    themeMode: theme,
    overrides: _overrides(repo),
  );
}

FakeCoachAttendanceRepository _repo() => FakeCoachAttendanceRepository()
  ..onDay = ((_) async => <CoachSession>[sampleSession('s1')])
  ..onRoster = (_) async => <RosterMember>[
        sampleMember('1', name: 'An Chờ'),
        sampleMember('2',
            name: 'Bình Đạt',
            status: SessionStatus.confirmedPass,
            percent: 90,
            dp: 55,
            note: 'Thủ tốt',
            otherBranch: true),
        sampleMember('3',
            name: 'Chi Chưa', status: SessionStatus.upcoming, checkedIn: false),
      ];

void main() {
  testWidgets('shows a shimmer while loading', (tester) async {
    final repo = FakeCoachAttendanceRepository()
      ..onRoster = (_) => Completer<List<RosterMember>>().future;
    await _pump(tester, repo);
    await tester.pump();
    expect(find.byType(ShimmerList), findsOneWidget);
  });

  testWidgets('an empty roster says so', (tester) async {
    await _pump(tester, FakeCoachAttendanceRepository());
    await tester.pumpAndSettle();
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('CHƯA CÓ HỌC VIÊN'), findsOneWidget);
  });

  testWidgets('a refusal is shown with a retry', (tester) async {
    var calls = 0;
    final repo = FakeCoachAttendanceRepository()
      ..onRoster = (_) async {
        if (++calls == 1) {
          throw const ApiException(
              code: 'NOT_FOUND',
              message: 'Không tìm thấy buổi tập',
              statusCode: 404);
        }
        return <RosterMember>[sampleMember('1')];
      };
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.byType(ErrorState), findsOneWidget);
    await tester.tap(find.text('THỬ LẠI'));
    await tester.pumpAndSettle();
    expect(find.text('Học viên 1'), findsOneWidget);
  });

  for (final theme in <ThemeMode>[ThemeMode.dark, ThemeMode.light]) {
    testWidgets('header, counts and learner details ($theme)', (tester) async {
      await _pump(tester, _repo(), theme: theme);
      await tester.pumpAndSettle();
      expect(find.text('Boxing tối'), findsOneWidget);
      expect(find.text('3 đăng ký · 2 đã check-in'), findsOneWidget);
      expect(find.text('1/3'), findsOneWidget);
      expect(find.text('Tất cả (3)'), findsOneWidget);
      expect(find.text('Chưa đánh giá (2)'), findsOneWidget);
      expect(find.text('Đã đánh giá (1)'), findsOneWidget);
      expect(find.text('CHỜ ĐÁNH GIÁ'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Thủ tốt'), 200);
      expect(find.text('Hoàn thành 90% · +55 DP'), findsOneWidget);
      expect(find.text('KHÁC CHI NHÁNH'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Chi Chưa'), 200);
      expect(find.text('CHƯA CHECK-IN'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the filters narrow the list', (tester) async {
    await _pump(tester, _repo());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã đánh giá (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Bình Đạt'), findsOneWidget);
    expect(find.text('An Chờ'), findsNothing);
    await tester.tap(find.text('Chưa đánh giá (2)'));
    await tester.pumpAndSettle();
    expect(find.text('An Chờ'), findsOneWidget);
    expect(find.text('Bình Đạt'), findsNothing);
  });

  testWidgets('an empty group offers to see everyone', (tester) async {
    final repo = FakeCoachAttendanceRepository()
      ..onRoster = (_) async => <RosterMember>[sampleMember('1')];
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã đánh giá (0)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('XEM TẤT CẢ'));
    await tester.tap(find.text('XEM TẤT CẢ'));
    await tester.pumpAndSettle();
    expect(find.text('Học viên 1'), findsOneWidget);
  });

  testWidgets('without a date the roster still works', (tester) async {
    final repo = _repo();
    await _pump(tester, repo, date: null);
    await tester.pumpAndSettle();
    expect(find.text('3 đăng ký · 2 đã check-in'), findsOneWidget);
    expect(find.text('Boxing tối'), findsNothing);
    expect(repo.days, isEmpty);
  });

  testWidgets('tapping a session card opens its learners', (tester) async {
    final router = GoRouter(
      initialLocation: CoachPaths.today,
      routes: <RouteBase>[
        GoRoute(
            path: CoachPaths.today,
            builder: (_, __) => const Scaffold(body: CoachTodayView())),
        GoRoute(
          path: CoachPaths.sessionPattern,
          builder: (_, state) => CoachSessionScreen(
            sessionId: state.pathParameters['id']!,
            date: state.uri.queryParameters['date'],
          ),
        ),
      ],
    );
    await pumpHvp(tester, Router<Object>.withConfig(config: router),
        overrides: _overrides(_repo()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Boxing tối'));
    await tester.pumpAndSettle();
    expect(find.byType(CoachSessionScreen), findsOneWidget);
    expect(find.text('An Chờ'), findsOneWidget);
  });
}
