import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hvp_forging/app/route_paths.dart';
import 'package:hvp_forging/app/shell/profile_tab.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/widgets/empty_state.dart';
import 'package:hvp_forging/core/widgets/error_state.dart';
import 'package:hvp_forging/core/widgets/shimmer_box.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/profile/presentation/providers/profile_providers.dart';
import 'package:hvp_forging/features/schedule/domain/schedule_models.dart';
import 'package:hvp_forging/features/schedule/presentation/providers/schedule_providers.dart';
import 'package:hvp_forging/features/work_log/data/work_log_repository_impl.dart';
import 'package:hvp_forging/features/work_log/domain/work_log.dart';
import 'package:hvp_forging/features/work_log/presentation/work_log_providers.dart';
import 'package:hvp_forging/features/work_log/presentation/work_log_screen.dart';

import '../../helpers/scripted_adapter.dart';
import '../../helpers/test_harness.dart';
import '../profile/fixtures.dart';
import 'fixtures.dart';

List<Override> _overrides(FakeWorkLogRepository repo) => <Override>[
      workLogRepositoryProvider.overrideWithValue(repo),
      scheduleTodayProvider.overrideWithValue(DateTime.utc(2026, 3, 4)),
      currentUserIdProvider.overrideWithValue('u1'),
    ];

Future<void> _pump(WidgetTester tester, FakeWorkLogRepository repo,
    {ThemeMode theme = ThemeMode.dark}) async {
  await pumpHvp(tester, const WorkLogScreen(),
      themeMode: theme, overrides: _overrides(repo));
}

Future<void> _tap(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows a shimmer while loading', (tester) async {
    final repo = FakeWorkLogRepository()
      ..onFetch = (_) => Completer<WorkLogPage>().future;
    await _pump(tester, repo);
    await tester.pump();
    expect(find.byType(ShimmerList), findsOneWidget);
  });

  testWidgets('the error state retries', (tester) async {
    var calls = 0;
    final repo = FakeWorkLogRepository()
      ..onFetch = (_) async {
        if (++calls == 1) {
          throw const ApiException(
              code: 'X', message: 'Lỗi mạng', statusCode: 500);
        }
        return WorkLogPage(items: <WorkLogEntry>[sampleEntry('1')]);
      };
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.byType(ErrorState), findsOneWidget);
    await _tap(tester, 'THỬ LẠI');
    expect(find.byType(ErrorState), findsNothing);
  });

  for (final theme in <ThemeMode>[ThemeMode.dark, ThemeMode.light]) {
    testWidgets('lists sessions with totals ($theme)', (tester) async {
      final repo = FakeWorkLogRepository()
        ..onFetch = (_) async => WorkLogPage(
              items: <WorkLogEntry>[sampleEntry('1')],
              total: 4,
              passed: 3,
              dp: 180,
              marks: 15,
            );
      await _pump(tester, repo, theme: theme);
      await tester.pumpAndSettle();
      expect(find.text('180'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('+60 DP · +10 Marks'), 200);
      expect(find.text('Thứ Tư · 04/03/2026 · 18:30–19:30'), findsOneWidget);
      expect(find.text('The Corner · Coach Tuấn'), findsOneWidget);
      expect(find.text('Jab và Cross'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('filters by status and date, and clears them', (tester) async {
    final repo = FakeWorkLogRepository();
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.text('CHƯA CÓ BUỔI TẬP NÀO'), findsOneWidget);
    await _tap(tester, 'Chờ xác nhận');
    expect(repo.calls.last, const WorkLogQuery(status: WorkLogStatus.awaiting));
    await _tap(tester, 'TỪ NGÀY');
    await _tap(tester, 'OK');
    expect(repo.calls.last.from, DateTime.utc(2026, 3, 4));
    expect(find.byType(EmptyState), findsOneWidget);
    await _tap(tester, 'XOÁ BỘ LỌC');
    expect(find.text('CHƯA CÓ BUỔI TẬP NÀO'), findsOneWidget);
  });

  testWidgets('moves between pages', (tester) async {
    final repo = FakeWorkLogRepository()
      ..onFetch = (q) async => WorkLogPage(
          items: <WorkLogEntry>[sampleEntry('${q.page}')],
          page: q.page,
          totalPages: 2);
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Trang sau'), 300);
    await _tap(tester, 'Trang sau');
    expect(repo.calls.last.page, 2);
  });

  testWidgets('opens from Hồ sơ, and a row opens the session', (tester) async {
    final repo = FakeWorkLogRepository()
      ..onFetch =
          (_) async => WorkLogPage(items: <WorkLogEntry>[sampleEntry('1')]);
    final router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
            path: '/', builder: (_, __) => const Scaffold(body: ProfileTab())),
        GoRoute(
            path: StudentPaths.workLog,
            builder: (_, __) => const WorkLogScreen()),
        GoRoute(
            path: StudentPaths.sessionPattern,
            builder: (_, state) =>
                Text('session ${state.pathParameters['id']}')),
      ],
    );
    await pumpHvp(
      tester,
      Router<Object>.withConfig(config: router),
      overrides: <Override>[
        ..._overrides(repo),
        profileRepositoryProvider.overrideWithValue(FakeProfileRepository()),
        currentUserProvider.overrideWithValue(null),
      ],
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'Nhật ký tập luyện');
    expect(find.byType(WorkLogScreen), findsOneWidget);
    await _tap(tester, 'Boxing tối');
    expect(find.text('session s1'), findsOneWidget);
  });

  test('fetch sends the filter and maps entries and totals', () async {
    final adapter = ScriptedAdapter((_) => okEnvelope(<Object>[
          <String, dynamic>{
            'attendanceId': 'a1',
            'session': <String, dynamic>{
              'id': 's1',
              'title': null,
              'sessionType': 'PT',
              'isExam': true,
              'date': '2026-03-04',
              'startsAt': '2026-03-04T11:30:00.000Z',
              'endsAt': '2026-03-04T12:30:00.000Z',
              'branch': <String, dynamic>{'name': 'The Corner'},
              'coach': <String, dynamic>{'fullName': 'Tuấn'},
              'lessonPlan': null,
            },
            'status': 'CONFIRMED_PASS',
            'completionPercent': 90,
            'dpAwarded': 60,
            'marksAwarded': 10,
            'attitudeReason': 'Chủ động',
            'coachNote': 'Tốt',
          },
        ], meta: <String, dynamic>{
          'page': 1,
          'totalPages': 3,
          'total': 50,
          'totals': <String, dynamic>{'passed': 40, 'dp': 2000, 'marks': 200},
        }));
    final repo = WorkLogRepositoryImpl(ApiClient(
        Dio(BaseOptions(baseUrl: 'http://test/api/v1'))
          ..httpClientAdapter = adapter));
    final page = await repo.fetch(WorkLogQuery(
        status: WorkLogStatus.passed, to: DateTime.utc(2026, 3, 4)));
    expect(adapter.requests.single.path, '/me/work-log');
    expect(adapter.requests.single.queryParameters, <String, dynamic>{
      'page': 1,
      'status': 'CONFIRMED_PASS',
      'to': '2026-03-04',
    });
    expect((page.total, page.passed, page.dp, page.marks), (50, 40, 2000, 200));
    final entry = page.items.single;
    expect(entry.displayTitle, 'PT 1-1');
    expect(entry.status, SessionStatus.confirmedPass);
    expect(entry.lessonPlanTitle, isNull);
    expect((entry.attitudeReason, entry.coachNote), ('Chủ động', 'Tốt'));
  });
}
