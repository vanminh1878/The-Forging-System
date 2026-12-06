import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/widgets/empty_state.dart';
import 'package:hvp_forging/core/widgets/error_state.dart';
import 'package:hvp_forging/core/widgets/shimmer_box.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/coach_attendance/data/coach_attendance_api.dart';
import 'package:hvp_forging/features/coach_attendance/data/coach_attendance_repository_impl.dart';
import 'package:hvp_forging/features/coach_attendance/domain/history.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/coach_attendance_providers.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/screens/coach_history_tab.dart';
import 'package:hvp_forging/features/schedule/domain/schedule_models.dart';
import 'package:hvp_forging/features/schedule/presentation/providers/schedule_providers.dart';

import '../../helpers/scripted_adapter.dart';
import '../../helpers/test_harness.dart';
import 'fixtures.dart';

HistoryEntry _entry(String id) => HistoryEntry(
      attendanceId: id,
      sessionId: 's1',
      sessionTitle: 'Boxing tối',
      startsAt: DateTime.parse('2026-03-04T11:30:00Z'),
      memberName: 'Học viên $id',
      status: SessionStatus.confirmedPass,
      completionPercent: 90,
      dpAwarded: 60,
      marksAwarded: 10,
      attitudeReason: 'Chủ động',
      coachNote: 'Thủ tốt',
      confirmedAt: DateTime.parse('2026-03-04T12:35:00Z'),
    );

Future<ProviderContainer> _pump(
    WidgetTester tester, FakeCoachAttendanceRepository repo,
    {ThemeMode theme = ThemeMode.dark}) async {
  await pumpHvp(
    tester,
    const Scaffold(body: CoachHistoryTab()),
    themeMode: theme,
    overrides: <Override>[
      coachAttendanceRepositoryProvider.overrideWithValue(repo),
      scheduleTodayProvider.overrideWithValue(coachToday),
      currentUserIdProvider.overrideWithValue('coach1'),
    ],
  );
  return ProviderScope.containerOf(
      tester.element(find.byType(CoachHistoryTab)));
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
    final repo = FakeCoachAttendanceRepository()
      ..onHistory = (_) => Completer<HistoryPage>().future;
    await _pump(tester, repo);
    await tester.pump();
    expect(find.byType(ShimmerList), findsOneWidget);
  });

  testWidgets('an empty history offers to reload', (tester) async {
    await _pump(tester, FakeCoachAttendanceRepository());
    await tester.pumpAndSettle();
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('BẠN CHƯA CHẤM LƯỢT NÀO'), findsOneWidget);
  });

  testWidgets('the error state retries', (tester) async {
    var calls = 0;
    final repo = FakeCoachAttendanceRepository()
      ..onHistory = (_) async {
        if (++calls == 1) {
          throw const ApiException(
              code: 'X', message: 'Lỗi mạng', statusCode: 500);
        }
        return HistoryPage(items: <HistoryEntry>[_entry('1')], total: 1);
      };
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.byType(ErrorState), findsOneWidget);
    await _tap(tester, 'THỬ LẠI');
    expect(find.byType(ErrorState), findsNothing);
  });

  for (final theme in <ThemeMode>[ThemeMode.dark, ThemeMode.light]) {
    testWidgets('lists reviews with totals ($theme)', (tester) async {
      final repo = FakeCoachAttendanceRepository()
        ..onHistory = (_) async => HistoryPage(
            items: <HistoryEntry>[_entry('1')],
            total: 7,
            passed: 5,
            dp: 2150,
            attitude: 2);
      await _pump(tester, repo, theme: theme);
      await tester.pumpAndSettle();
      expect(find.text('7'), findsOneWidget);
      expect(find.text('2.150'), findsOneWidget);
      await tester.scrollUntilVisible(find.textContaining('Chấm lúc'), 200);
      expect(find.text('Hoàn thành 90% · +60 DP · +10 Marks'), findsOneWidget);
      expect(find.text('THÁI ĐỘ: CHỦ ĐỘNG'), findsOneWidget);
      expect(find.text('Boxing tối · 04/03/2026 18:30'), findsOneWidget);
      expect(find.text('Chấm lúc 04/03/2026 19:35'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('filters and pages, going back to page 1 on a new filter',
      (tester) async {
    final repo = FakeCoachAttendanceRepository()
      ..onHistory = (q) async => HistoryPage(
          items: <HistoryEntry>[_entry('${q.page}')],
          page: q.page,
          totalPages: 3,
          total: 41);
    final container = await _pump(tester, repo);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Trang sau'), 300);
    await _tap(tester, 'Trang sau');
    expect(repo.historyCalls.last.page, 2);

    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await _tap(tester, 'Chưa đạt');
    expect(repo.historyCalls.last,
        const HistoryQuery(status: HistoryStatus.failed));

    container
        .read(coachHistoryQueryProvider.notifier)
        .setRange(DateTime.utc(2026, 3, 1), DateTime.utc(2026, 3, 4));
    await tester.pumpAndSettle();
    expect(find.text('01/03/2026'), findsOneWidget);
    expect(find.text('04/03/2026'), findsOneWidget);
    expect(repo.historyCalls.last.status, HistoryStatus.failed);
    await _tap(tester, 'Bỏ lọc ngày');
    expect(repo.historyCalls.last.from, isNull);
  });

  testWidgets('an empty filter result can be cleared', (tester) async {
    final repo = FakeCoachAttendanceRepository();
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    await _tap(tester, 'Vắng mặt');
    expect(find.text('KHÔNG CÓ LƯỢT CHẤM NÀO KHỚP BỘ LỌC'), findsOneWidget);
    await _tap(tester, 'XOÁ BỘ LỌC');
    expect(find.text('BẠN CHƯA CHẤM LƯỢT NÀO'), findsOneWidget);
  });

  testWidgets('picking days filters, and never reverses the range',
      (tester) async {
    final repo = FakeCoachAttendanceRepository();
    final container = await _pump(tester, repo);
    await tester.pumpAndSettle();
    await _tap(tester, 'ĐẾN NGÀY');
    expect(find.byType(DatePickerDialog), findsOneWidget);
    // Today (04/03/2026) is preselected.
    await _tap(tester, 'OK');
    expect(repo.historyCalls.last.to, DateTime.utc(2026, 3, 4));
    expect(repo.historyCalls.last.from, isNull);

    container
        .read(coachHistoryQueryProvider.notifier)
        .setRange(null, DateTime.utc(2026, 3, 2));
    await tester.pumpAndSettle();
    // A start after the end moves the end along.
    await _tap(tester, 'TỪ NGÀY');
    await _tap(tester, 'OK');
    expect(repo.historyCalls.last.from, DateTime.utc(2026, 3, 4));
    expect(repo.historyCalls.last.to, DateTime.utc(2026, 3, 4));
  });

  test('history sends the filter and reads the totals', () async {
    final adapter = ScriptedAdapter((_) => okEnvelope(<Object>[
          <String, dynamic>{
            'attendanceId': 'a1',
            'session': <String, dynamic>{
              'id': 's1',
              'title': null,
              'startsAt': '2026-03-04T11:30:00.000Z',
            },
            'member': <String, dynamic>{'id': 'm1', 'fullName': 'An'},
            'status': 'ABSENT',
            'completionPercent': null,
            'confirmedAt': '2026-03-04T12:00:00.000Z',
          },
        ], meta: <String, dynamic>{
          'page': 2,
          'totalPages': 4,
          'total': 70,
          'totals': <String, dynamic>{'passed': 60, 'dp': 3000, 'attitude': 8},
        }));
    final repo = CoachAttendanceRepositoryImpl(CoachAttendanceApi(ApiClient(
        Dio(BaseOptions(baseUrl: 'http://test/api/v1'))
          ..httpClientAdapter = adapter)));
    final page = await repo.history(HistoryQuery(
        status: HistoryStatus.absent,
        from: DateTime.utc(2026, 3, 1),
        to: DateTime.utc(2026, 3, 4),
        page: 2));
    expect(adapter.requests.single.path, '/coach/attendance-history');
    expect(adapter.requests.single.queryParameters, <String, dynamic>{
      'page': 2,
      'status': 'ABSENT',
      'from': '2026-03-01',
      'to': '2026-03-04',
    });
    expect((page.page, page.totalPages, page.total), (2, 4, 70));
    expect((page.passed, page.dp, page.attitude), (60, 3000, 8));
    expect(page.items.single.sessionTitle, isNull);
    expect(page.items.single.status, SessionStatus.absent);

    await repo.history(const HistoryQuery());
    expect(adapter.requests.last.queryParameters, <String, dynamic>{'page': 1});
  });
}
