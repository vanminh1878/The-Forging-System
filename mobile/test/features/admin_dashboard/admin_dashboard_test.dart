import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hvp_forging/core/config/app_config.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/network/dio_factory.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/core/widgets/hvp_sub_nav.dart';
import 'package:hvp_forging/features/admin_dashboard/data/admin_dashboard_repository_impl.dart';
import 'package:hvp_forging/features/admin_dashboard/domain/dashboard_summary.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/admin_dashboard_providers.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/admin_dashboard_screen.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/dashboard_risk_list_screen.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/risk_reminder_button.dart';

import '../../helpers/scripted_adapter.dart';
import '../../helpers/test_harness.dart';

DashboardSummary _summary() => const DashboardSummary(
      activity: DashboardActivity(
          activeMembers: 24,
          attendedMembers: 18,
          attendanceRate: 75,
          weeklyActiveRate: 67,
          averageSessionsPerMember: 1.5,
          attendanceSeries: <DashboardAttendancePoint>[
            DashboardAttendancePoint(day: '2026-12-01', count: 12),
            DashboardAttendancePoint(day: '2026-12-02', count: 18),
          ],
          monthlyAttendanceSeries: <DashboardAttendancePoint>[
            DashboardAttendancePoint(day: '2026-01-01', count: 10),
            DashboardAttendancePoint(day: '2026-02-01', count: 20),
          ]),
      weeklyGoal: DashboardWeeklyGoal(
          membersAtGoal: 12,
          hitRate: 50,
          streakRetention:
              DashboardStreakRetention(weeks4: 30, weeks8: 20, weeks12: 10)),
      challenges: DashboardChallenges(
          completed: 6, participants: 10, completionRate: 60),
      rankDistribution: <DashboardRank>[
        DashboardRank(order: 1, name: 'Khởi đầu', count: 8)
      ],
      marks: DashboardMarks(
          issued: 800, redeemed: 120, circulating: 680, giftCostVnd: '500000'),
      retention: DashboardRetention(
          renewalsCompleted: 4,
          renewalRequests: 6,
          renewalRate: 67,
          comebackMembers: 2),
      riskCount: 1,
      risks: <DashboardRisk>[
        DashboardRisk(
            memberId: 'member-1',
            fullName: 'Nguyễn An',
            reasons: <String>['Vắng tập từ 14 ngày'])
      ],
      armory: DashboardArmory(
          pendingRedemptions: 2,
          deliveredRedemptions: 5,
          totalStock: 12,
          outOfStockRewards: 1,
          history: <DashboardRedemption>[
            DashboardRedemption(
                rewardName: 'Găng tập', status: 'DELIVERED', count: 3)
          ]),
    );

class _FakeDashboardRepository implements AdminDashboardRepository {
  @override
  Future<DashboardRiskPage> riskMembers(
          {String? query,
          String? branchId,
          int page = 1,
          List<String> branchIds = const []}) async =>
      DashboardRiskPage(
          items: _summary().risks, page: page, totalPages: 1, total: 1);

  @override
  Future<void> remindRiskMember(String memberId,
      {String? branchId, List<String> branchIds = const []}) async {}
  @override
  Future<DashboardSummary> summary(
          {required String period,
          String? branchId,
          String? date,
          String? classId,
          String? chartMonth,
          List<String> branchIds = const []}) async =>
      _summary();
}

class _PendingReminderRepository extends _FakeDashboardRepository {
  final completer = Completer<void>();
  int calls = 0;

  @override
  Future<void> remindRiskMember(String memberId,
      {String? branchId, List<String> branchIds = const []}) {
    calls++;
    return completer.future;
  }
}

class _PagedRiskRepository extends _FakeDashboardRepository {
  @override
  Future<DashboardRiskPage> riskMembers(
          {String? query,
          String? branchId,
          int page = 1,
          List<String> branchIds = const []}) async =>
      DashboardRiskPage(
        items: page == 1
            ? const [
                DashboardRisk(
                    memberId: 'm', fullName: 'Nguyễn An', reasons: ['Vắng tập'])
              ]
            : const [],
        page: page,
        totalPages: page == 1 ? 2 : 1,
        total: 1,
      );
}

void main() {
  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
        'dashboard handles narrow screens and larger text in ${theme.name}',
        (tester) async {
      await pumpHvp(
          tester,
          const MediaQuery(
            data: MediaQueryData(
                size: Size(320, 844), textScaler: TextScaler.linear(1.3)),
            child: Scaffold(body: AdminDashboardScreen()),
          ),
          themeMode: theme,
          overrides: <Override>[
            adminDashboardRepositoryProvider
                .overrideWithValue(_FakeDashboardRepository()),
            dashboardClassesProvider.overrideWith((ref) async => []),
          ]);
      tester.view.physicalSize = const Size(960, 2532);
      await tester.pumpAndSettle();
      expect(find.text('Bức tranh hoạt động'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('GIA HẠN & GIỮ CHÂN'), 250,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('GIA HẠN & GIỮ CHÂN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('GIA HẠN & GIỮ CHÂN'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -550));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('ĐIỂM & HẠNG'), -250,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('ĐIỂM & HẠNG'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ĐIỂM & HẠNG'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -550));
      await tester.pumpAndSettle();
      final error = tester.takeException();
      expect(error, isNull,
          reason: error is FlutterError ? error.toStringDeep() : '$error');
    });
  }
  testWidgets('risk list can recover when a later page becomes empty',
      (tester) async {
    await pumpHvp(tester, const DashboardRiskListScreen(), overrides: [
      adminDashboardRepositoryProvider
          .overrideWithValue(_PagedRiskRepository()),
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trang sau'));
    await tester.pumpAndSettle();
    expect(find.text('KHÔNG CÓ HỌC VIÊN Ở TRANG NÀY'), findsOneWidget);
    await tester.tap(find.text('Về trang đầu'));
    await tester.pumpAndSettle();
    expect(find.text('Nguyễn An'), findsOneWidget);
  });
  testWidgets('reminder cannot be submitted twice while in flight',
      (tester) async {
    final repository = _PendingReminderRepository();
    await pumpHvp(
        tester, const Scaffold(body: RiskReminderButton(memberId: 'm')),
        overrides: [
          adminDashboardRepositoryProvider.overrideWithValue(repository),
        ]);
    await tester.tap(find.text('GỬI LỜI NHẮC'));
    await tester.pump();
    expect(find.text('ĐANG XỬ LÝ…'), findsOneWidget);
    expect(repository.calls, 1);
    repository.completer.complete();
    await tester.pumpAndSettle();
    expect(find.text('GỬI LỜI NHẮC'), findsOneWidget);
  });
  test('maps dashboard summary and sends a reminder', () async {
    final dio = createApiDio(
        config: const AppConfig(
            apiBaseUrl: 'http://test.local/api/v1', tenantCode: 'hvp'),
        tokens: MemoryTokenStore(
            const StoredTokens(accessToken: 'a', refreshToken: 'r')));
    final adapter =
        ScriptedAdapter((request) => okEnvelope(request.method == 'POST'
            ? <String, dynamic>{'sent': true}
            : <String, dynamic>{
                'activity': <String, dynamic>{
                  'activeMembers': 24,
                  'attendedMembers': 18,
                  'attendanceRate': 75,
                  'weeklyActiveRate': 67,
                  'averageSessionsPerMember': 1.5,
                  'attendanceSeries': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'day': '2026-12-01',
                      'attendanceCount': 12
                    }
                  ],
                },
                'weeklyGoal': <String, dynamic>{
                  'membersAtGoal': 12,
                  'hitRate': 50,
                  'streakRetention': <String, dynamic>{
                    'weeks4': 30,
                    'weeks8': 20,
                    'weeks12': 10,
                  }
                },
                'challenges': <String, dynamic>{
                  'completed': 6,
                  'participants': 10,
                  'completionRate': 60
                },
                'rankDistribution': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'rankOrder': 1,
                    'rankName': 'Khởi đầu',
                    'memberCount': 8
                  }
                ],
                'marks': <String, dynamic>{
                  'issued': 800,
                  'redeemed': 120,
                  'circulating': 680,
                  'giftCostVnd': '9007199254740993',
                },
                'retention': <String, dynamic>{
                  'renewalsCompleted': 4,
                  'renewalRequests': 6,
                  'renewalRate': 67,
                  'comebackMembers': 2,
                  'byClass': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'classId': 'c1',
                      'className': 'Lớp lịch sử',
                      'total': 4,
                      'renewed': 3,
                      'rate': 75
                    }
                  ],
                  'classUnknownPackages': 2,
                  'streakGroups': <String, dynamic>{
                    'withStreak': <String, dynamic>{'rate': 0},
                    'withoutStreak': <String, dynamic>{'rate': null},
                    'unknown': 5,
                  },
                },
                'risks': <Map<String, dynamic>>[],
                'armory': <String, dynamic>{
                  'pendingRedemptions': 2,
                  'deliveredRedemptions': 5,
                  'totalStock': 12,
                  'outOfStockRewards': 1,
                  'history': <Map<String, dynamic>>[]
                },
              }));
    dio.httpClientAdapter = adapter;
    final repo = AdminDashboardRepositoryImpl(ApiClient(dio));
    final summary = await repo.summary(
        period: 'MONTH',
        date: '2026-11-01',
        classId: 'class-1',
        chartMonth: '2026-10',
        branchIds: ['a', 'b']);
    await repo.remindRiskMember('member-1');
    expect(summary.activity.activeMembers, 24);
    expect(summary.activity.averageSessionsPerMember, 1.5);
    expect(summary.weeklyGoal.streakRetention.weeks8, 20);
    expect(summary.marks.giftCostVnd, '9007199254740993');
    expect(summary.retention.renewalRate, 67);
    expect(summary.retention.withStreakRate, 0);
    expect(summary.retention.withoutStreakRate, isNull);
    expect(summary.retention.unknownStreakCount, 5);
    expect(summary.retention.classes.single.name, 'Lớp lịch sử');
    expect(summary.retention.classes.single.rate, 75);
    expect(summary.retention.classUnknownPackages, 2);
    expect(summary.armory.totalStock, 12);
    expect(adapter.requests.map((r) => r.path),
        <String>['/admin/dashboard', '/admin/dashboard/risks/member-1/remind']);
    expect(adapter.requests.first.queryParameters,
        containsPair('chartMonth', '2026-10'));
    expect(adapter.requests.first.queryParameters,
        containsPair('branchIds', 'a,b'));
    expect(adapter.requests.first.queryParameters,
        containsPair('classId', 'class-1'));
  });

  test('maps paginated risks and preserves multi-branch filters for reminders',
      () async {
    final dio = createApiDio(
      config: const AppConfig(
          apiBaseUrl: 'http://test.local/api/v1', tenantCode: 'hvp'),
      tokens: MemoryTokenStore(
          const StoredTokens(accessToken: 'a', refreshToken: 'r')),
    );
    final adapter = ScriptedAdapter((request) => request.method == 'POST'
        ? okEnvelope({'sent': true})
        : okEnvelope([
            {
              'memberId': 'm',
              'fullName': 'Nguyễn An',
              'membershipName': 'Gói tập tháng',
              'reasons': ['Vắng tập']
            }
          ], meta: {
            'page': 2,
            'limit': 20,
            'total': 21,
            'totalPages': 2
          }));
    dio.httpClientAdapter = adapter;
    final repo = AdminDashboardRepositoryImpl(ApiClient(dio));
    final page =
        await repo.riskMembers(query: ' An ', page: 2, branchIds: ['a', 'b']);
    await repo.remindRiskMember('m', branchIds: ['a', 'b']);
    expect(page.total, 21);
    expect(page.page, 2);
    expect(page.items.single.fullName, 'Nguyễn An');
    expect(page.items.single.membershipName, 'Gói tập tháng');
    expect(adapter.requests.first.queryParameters,
        containsPair('branchIds', 'a,b'));
    expect(adapter.requests.first.queryParameters, containsPair('q', 'An'));
    expect(adapter.requests.last.queryParameters,
        containsPair('branchIds', 'a,b'));
  });

  testWidgets('switches dashboard report tabs', (tester) async {
    await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
        overrides: <Override>[
          adminDashboardRepositoryProvider
              .overrideWithValue(_FakeDashboardRepository())
        ]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Bức tranh hoạt động'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('HOẠT ĐỘNG HỌC VIÊN'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pump();
    expect(find.text('HOẠT ĐỘNG HỌC VIÊN'), findsOneWidget);
    expect(find.text('HỌC VIÊN ĐI HỌC'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('GIA HẠN & GIỮ CHÂN'), -250,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('GIA HẠN & GIỮ CHÂN'));
    await tester.pump();
    await tester.tap(find.text('GIA HẠN & GIỮ CHÂN'));
    await tester.pumpAndSettle();
    expect(find.text('GIỮ NHỊP TẬP'), findsOneWidget);
    await tester.fling(find.byType(ListView), const Offset(0, -900), 1000);
    await tester.pumpAndSettle();
    expect(find.text('NGUY CƠ KHÔNG GIA HẠN'), findsOneWidget);
    expect(find.text('Nguyễn An'), findsOneWidget);
  });

  testWidgets(
      'dashboard overview keeps equal hero height and framed queue actions',
      (tester) async {
    await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
        overrides: <Override>[
          adminDashboardRepositoryProvider
              .overrideWithValue(_FakeDashboardRepository()),
          dashboardClassesProvider.overrideWith((ref) async => []),
        ]);
    await tester.pumpAndSettle();
    final weekly = tester.getBottomLeft(find.text('đi tập tuần này')).dy;
    final challenge =
        tester.getBottomLeft(find.text('hoàn thành challenge')).dy;
    expect(weekly, lessThanOrEqualTo(challenge));
    expect(find.text('2'), findsWidgets);
    expect(find.text('2 ›'), findsNothing);
    await tester.scrollUntilVisible(find.byType(HvpSubNav), 250,
        scrollable: find.byType(Scrollable).first);
    expect(tester.getSize(find.byType(HvpSubNav)).width, 390);
    await tester.scrollUntilVisible(find.text('Theo tháng'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Xem ngày trước'), findsNothing);
    expect(find.byTooltip('Xem ngày sau'), findsNothing);
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
  });

  testWidgets(
      'monthly chart uses real series and exposes values to accessibility',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
        overrides: <Override>[
          adminDashboardRepositoryProvider
              .overrideWithValue(_FakeDashboardRepository()),
          dashboardClassesProvider.overrideWith((ref) async => []),
        ]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Theo tháng'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Theo tháng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Theo tháng'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Tháng 01: 10 lượt')), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
