import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hvp_forging/core/config/app_config.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/network/dio_factory.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/features/admin_dashboard/data/admin_dashboard_repository_impl.dart';
import 'package:hvp_forging/features/admin_dashboard/domain/dashboard_summary.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/admin_dashboard_providers.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/admin_dashboard_screen.dart';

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
          issued: 800, redeemed: 120, circulating: 680, giftCostVnd: 500000),
      retention: DashboardRetention(
          renewalsCompleted: 4,
          renewalRequests: 6,
          renewalRate: 67,
          comebackMembers: 2),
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
  Future<List<DashboardRisk>> riskMembers(
          {String? query, String? branchId}) async =>
      _summary().risks;

  @override
  Future<void> remindRiskMember(String memberId, {String? branchId}) async {}
  @override
  Future<DashboardSummary> summary(
          {required String period, String? branchId}) async =>
      _summary();
}

class _FailingDashboardRepository extends _FakeDashboardRepository {
  @override
  Future<DashboardSummary> summary(
          {required String period, String? branchId}) async =>
      throw Exception('offline');
}

void main() {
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
                  'giftCostVnd': 500000,
                },
                'retention': <String, dynamic>{
                  'renewalsCompleted': 4,
                  'renewalRequests': 6,
                  'renewalRate': 67,
                  'comebackMembers': 2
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
    final summary = await repo.summary(period: 'MONTH');
    await repo.remindRiskMember('member-1');
    expect(summary.activity.activeMembers, 24);
    expect(summary.activity.averageSessionsPerMember, 1.5);
    expect(summary.weeklyGoal.streakRetention.weeks8, 20);
    expect(summary.marks.giftCostVnd, 500000);
    expect(summary.retention.renewalRate, 67);
    expect(summary.armory.totalStock, 12);
    expect(adapter.requests.map((r) => r.path),
        <String>['/admin/dashboard', '/admin/dashboard/risks/member-1/remind']);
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
    expect(find.text('HOẠT ĐỘNG HỌC VIÊN'), findsOneWidget);
    expect(find.text('HỌC VIÊN ĐI HỌC'), findsOneWidget);
    await tester.tap(find.text('GIA HẠN'));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(ListView), const Offset(0, -900), 1000);
    await tester.pumpAndSettle();
    expect(find.text('NGUY CƠ KHÔNG GIA HẠN'), findsOneWidget);
    expect(find.text('Nguyễn An'), findsOneWidget);
  });

  testWidgets('leaving before the summary loaded does not throw',
      (tester) async {
    await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
        overrides: <Override>[
          adminDashboardRepositoryProvider
              .overrideWithValue(_FailingDashboardRepository())
        ]);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
