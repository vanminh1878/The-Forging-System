import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hvp_forging/core/config/app_config.dart';
import 'package:hvp_forging/core/design/hvp_context.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/network/dio_factory.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/core/widgets/hvp_sub_nav.dart';
import 'package:hvp_forging/core/widgets/hvp_card.dart';
import 'package:hvp_forging/core/widgets/hvp_button.dart';
import 'package:hvp_forging/features/admin_dashboard/data/admin_dashboard_repository_impl.dart';
import 'package:hvp_forging/features/admin_dashboard/domain/dashboard_summary.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/admin_dashboard_providers.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/admin_dashboard_screen.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/dashboard_risk_list_screen.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/risk_reminder_button.dart';
import 'package:hvp_forging/features/class_admin/domain/class_models.dart';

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
          comebackMembers: 2,
          classes: <DashboardRenewalClass>[
            DashboardRenewalClass(
                id: 'class-1',
                name: 'Lớp có dữ liệu',
                total: 4,
                renewed: 3,
                rate: 75),
          ],
          classUnknownPackages: 2),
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

class _FailingDashboardRepository extends _FakeDashboardRepository {
  @override
  Future<DashboardSummary> summary(
          {required String period,
          String? branchId,
          String? date,
          String? classId,
          String? chartMonth,
          List<String> branchIds = const []}) async =>
      throw Exception('offline');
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

class _NoCohortDashboardRepository extends _FakeDashboardRepository {
  @override
  Future<DashboardSummary> summary(
      {required String period,
      String? branchId,
      String? date,
      String? classId,
      String? chartMonth,
      List<String> branchIds = const []}) async {
    final data = _summary();
    return DashboardSummary(
      activity: data.activity,
      weeklyGoal: data.weeklyGoal,
      challenges: data.challenges,
      rankDistribution: data.rankDistribution,
      marks: data.marks,
      retention: const DashboardRetention(
          renewalsCompleted: 0,
          renewalRequests: 0,
          renewalRate: 0,
          comebackMembers: 0,
          classUnknownPackages: 2),
      riskCount: data.riskCount,
      risks: data.risks,
      armory: data.armory,
    );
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
  for (final tab in <(String?, String)>[
    (null, 'HOẠT ĐỘNG HỌC VIÊN'),
    ('GIA HẠN & GIỮ CHÂN', 'TỶ LỆ GIA HẠN THEO LỚP'),
    ('ĐIỂM & HẠNG', 'HVP MARKS & CHI PHÍ QUÀ'),
  ]) {
    testWidgets('period reload hides stale report for ${tab.$2}',
        (tester) async {
      final request = Completer<DashboardSummary>();
      var attempts = 0;
      await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
          overrides: <Override>[
            adminDashboardProvider.overrideWith((ref) {
              if (ref.watch(dashboardPeriodProvider) != 'DAY') {
                return Future.value(_summary());
              }
              attempts++;
              return attempts == 1 ? request.future : Future.value(_summary());
            }),
            dashboardOverviewProvider.overrideWith((ref) async => _summary()),
            dashboardClassesProvider.overrideWith((ref) async => []),
          ]);
      await tester.pumpAndSettle();
      if (tab.$1 != null) {
        final target = find.text(tab.$1!);
        await tester.scrollUntilVisible(target, 250,
            scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }
      final container = ProviderScope.containerOf(
          tester.element(find.byType(AdminDashboardScreen)));
      container.read(dashboardPeriodProvider.notifier).state = 'DAY';
      await tester.pump();
      expect(find.text('Đang tải số liệu…', skipOffstage: false), findsWidgets);
      expect(find.text('TỔNG QUAN HOẠT ĐỘNG', skipOffstage: false),
          findsOneWidget);
      expect(find.text('VIỆC CẦN XỬ LÝ', skipOffstage: false), findsOneWidget);
      expect(find.text(tab.$2, skipOffstage: false), findsNothing);
      request.completeError(StateError('network'));
      await tester.pumpAndSettle();
      final retry = find
          .text('Không tải được số liệu · Thử lại', skipOffstage: false)
          .first;
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text(tab.$2, skipOffstage: false), findsOneWidget);
    });
  }
  testWidgets('armory summary fills card and shows real stock and totals',
      (tester) async {
    await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
        overrides: <Override>[
          adminDashboardRepositoryProvider
              .overrideWithValue(_FakeDashboardRepository()),
          dashboardClassesProvider.overrideWith((ref) async => []),
        ]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('ĐIỂM & HẠNG'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('ĐIỂM & HẠNG'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ĐIỂM & HẠNG'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('KHO QUÀ & TỔNG HỢP ĐỔI'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('12 / 1'), findsOneWidget);
    expect(find.text('2 / 5'), findsOneWidget);
    expect(find.text('Găng tập'), findsOneWidget);
    final button = find.byWidgetPredicate((widget) =>
        widget is HvpButton && widget.label == 'Xem lịch sử đổi quà');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    final card =
        find.ancestor(of: button, matching: find.byType(HvpCard)).first;
    expect(tester.getSize(button).width,
        closeTo(tester.getSize(card).width - 32, 2));
    expect(tester.takeException(), isNull);
  });
  testWidgets('rank bars use roman numerals and animate real counts',
      (tester) async {
    final base = _summary();
    final data = DashboardSummary(
      activity: base.activity,
      weeklyGoal: base.weeklyGoal,
      challenges: base.challenges,
      rankDistribution: List.generate(
          7,
          (index) => DashboardRank(
              order: index + 1,
              name: 'Hạng ${index + 1}',
              count: index == 0 ? 0 : index + 1)),
      marks: base.marks,
      retention: base.retention,
      riskCount: base.riskCount,
      risks: base.risks,
      armory: base.armory,
    );
    await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
        overrides: <Override>[
          adminDashboardProvider.overrideWith((ref) async => data),
          dashboardOverviewProvider.overrideWith((ref) async => data),
          dashboardClassesProvider.overrideWith((ref) async => []),
        ]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('ĐIỂM & HẠNG'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('ĐIỂM & HẠNG'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ĐIỂM & HẠNG'));
    await tester.pump();
    final bar = find.byWidgetPredicate((widget) =>
        widget is LinearProgressIndicator &&
        widget.semanticsLabel == 'Hạng 7, 7 học viên');
    expect(tester.widget<LinearProgressIndicator>(bar).value, 0);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<LinearProgressIndicator>(bar).value, greaterThan(0));
    expect(tester.widget<LinearProgressIndicator>(bar).value, lessThan(1));
    await tester.pumpAndSettle();
    expect(tester.widget<LinearProgressIndicator>(bar).value, 1);
    final emptyBar = find.byWidgetPredicate((widget) =>
        widget is LinearProgressIndicator &&
        widget.semanticsLabel == 'Hạng 1, 0 học viên');
    final empty = tester.widget<LinearProgressIndicator>(emptyBar);
    final colors = tester.element(emptyBar).hvp;
    expect(empty.value, 0);
    expect(empty.color, colors.gold);
    expect(empty.backgroundColor, colors.surfaceHighest);
    for (final numeral in ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII']) {
      expect(find.text(numeral), findsOneWidget);
    }
  });
  testWidgets(
      'attendance chart shows loading and retry when filter reload fails',
      (tester) async {
    final request = Completer<DashboardSummary>();
    var attempts = 0;
    await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
        overrides: <Override>[
          adminDashboardProvider.overrideWith((ref) {
            final month = ref.watch(dashboardChartMonthProvider);
            if (month == null) return Future.value(_summary());
            attempts++;
            return attempts == 1 ? request.future : Future.value(_summary());
          }),
          dashboardOverviewProvider.overrideWith((ref) async => _summary()),
          dashboardClassesProvider.overrideWith((ref) async => []),
        ]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('HỌC VIÊN ĐI HỌC'), 200,
        scrollable: find.byType(Scrollable).first);
    final container = ProviderScope.containerOf(
        tester.element(find.byType(AdminDashboardScreen)));
    container.read(dashboardChartMonthProvider.notifier).state = '2026-01';
    await tester.pump();
    expect(find.text('Đang tải biểu đồ đi học…'), findsOneWidget);
    expect(find.text('Trung bình mỗi ngày'), findsNothing);
    request.completeError(StateError('network'));
    await tester.pumpAndSettle();
    final retry = find.text('Không tải được biểu đồ · Thử lại');
    expect(retry, findsOneWidget);
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Không tải được biểu đồ · Thử lại'), findsNothing);
    expect(find.text('Trung bình mỗi ngày'), findsOneWidget);
  });
  testWidgets('entering retention refreshes summary before displaying rates',
      (tester) async {
    var calls = 0;
    final refresh = Completer<DashboardSummary>();
    await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
        overrides: <Override>[
          adminDashboardProvider.overrideWith((ref) {
            calls++;
            return calls == 1 ? Future.value(_summary()) : refresh.future;
          }),
          dashboardOverviewProvider.overrideWith((ref) async => _summary()),
          dashboardClassesProvider.overrideWith((ref) async => []),
        ]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('GIA HẠN & GIỮ CHÂN'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('GIA HẠN & GIỮ CHÂN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GIA HẠN & GIỮ CHÂN'));
    await tester.pump();
    expect(calls, 2);
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    expect(find.text('TỶ LỆ GIA HẠN THEO LỚP'), findsNothing);
    refresh.complete(_summary());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('GIA HẠN · KHÔNG STREAK'), 200,
        scrollable: find.byType(Scrollable).first);
    final withStreak = find
        .ancestor(
            of: find.text('GIA HẠN · CÓ STREAK'),
            matching: find.byType(HvpCard))
        .first;
    final withoutStreak = find
        .ancestor(
            of: find.text('GIA HẠN · KHÔNG STREAK'),
            matching: find.byType(HvpCard))
        .first;
    expect(tester.getSize(withStreak).height,
        tester.getSize(withoutStreak).height);
    expect(tester.takeException(), isNull);
  });
  testWidgets('renewal chart offers retry when the class directory fails',
      (tester) async {
    var attempts = 0;
    await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
        overrides: <Override>[
          adminDashboardRepositoryProvider
              .overrideWithValue(_NoCohortDashboardRepository()),
          dashboardClassesProvider.overrideWith((ref) async {
            attempts++;
            throw StateError('unavailable');
          }),
        ]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('GIA HẠN & GIỮ CHÂN'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('GIA HẠN & GIỮ CHÂN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GIA HẠN & GIỮ CHÂN'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.text('Không tải được danh sách lớp · Thử lại'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester
        .ensureVisible(find.text('Không tải được danh sách lớp · Thử lại'));
    await tester.pumpAndSettle();
    final previousAttempts = attempts;
    await tester.tap(find.text('Không tải được danh sách lớp · Thử lại'));
    await tester.pumpAndSettle();
    expect(attempts, previousAttempts + 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'renewal chart never labels missing enrollment history as zero percent',
      (tester) async {
    await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
        overrides: <Override>[
          adminDashboardRepositoryProvider
              .overrideWithValue(_NoCohortDashboardRepository()),
          dashboardClassesProvider.overrideWith((ref) async => <ClassSummary>[
                const ClassSummary(
                    id: 'class-2',
                    branchId: 'branch',
                    name: 'Lớp chưa có dữ liệu',
                    sessionTypeCode: 'GROUP',
                    weekdays: [],
                    startTime: '18:00',
                    durationMinutes: 60,
                    isActive: true,
                    enrolledCount: 0),
              ]),
        ]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('GIA HẠN & GIỮ CHÂN'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('GIA HẠN & GIỮ CHÂN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GIA HẠN & GIỮ CHÂN'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Lớp chưa có dữ liệu'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('—'), findsOneWidget);
    expect(find.textContaining('không phải 0%'), findsNothing);
    expect(find.textContaining('2 gói chưa xác định'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'renewal chart renders real rates and distinguishes classes without a cohort',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpHvp(tester, const Scaffold(body: AdminDashboardScreen()),
        overrides: <Override>[
          adminDashboardRepositoryProvider
              .overrideWithValue(_FakeDashboardRepository()),
          dashboardClassesProvider.overrideWith((ref) async => <ClassSummary>[
                const ClassSummary(
                    id: 'class-1',
                    branchId: 'branch',
                    name: 'Lớp có dữ liệu',
                    sessionTypeCode: 'GROUP',
                    weekdays: [],
                    startTime: '18:00',
                    durationMinutes: 60,
                    isActive: true,
                    enrolledCount: 4),
                const ClassSummary(
                    id: 'class-2',
                    branchId: 'branch',
                    name: 'Lớp chưa có dữ liệu',
                    sessionTypeCode: 'GROUP',
                    weekdays: [],
                    startTime: '18:00',
                    durationMinutes: 60,
                    isActive: true,
                    enrolledCount: 0),
              ]),
        ]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('GIA HẠN & GIỮ CHÂN'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('GIA HẠN & GIỮ CHÂN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GIA HẠN & GIỮ CHÂN'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Lớp có dữ liệu'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('75%'), findsWidgets);
    expect(find.text('Lớp chưa có dữ liệu'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.textContaining('2 gói chưa xác định'), findsOneWidget);
    expect(
        find.bySemanticsLabel(RegExp(
            'Lớp có dữ liệu: gia hạn 75%, 3 trên 4 gói; mức cảnh báo')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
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
      expect(find.text('Đây là bức tranh hoạt động của phòng tập.'),
          findsOneWidget);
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
              .overrideWithValue(_FakeDashboardRepository()),
          dashboardClassesProvider.overrideWith((ref) async => []),
        ]);
    await tester.pump();
    await tester.pump();
    expect(
        find.text('Đây là bức tranh hoạt động của phòng tập.'), findsOneWidget);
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
    await tester.scrollUntilVisible(find.text('GIỮ NHỊP TẬP'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('GIỮ NHỊP TẬP'), findsOneWidget);
    await tester.fling(find.byType(ListView), const Offset(0, -900), 1000);
    await tester.pumpAndSettle();
    expect(find.text('NGUY CƠ KHÔNG GIA HẠN'), findsNothing);
    expect(find.text('Nguyễn An'), findsNothing);
    final riskButton = find.text('Xem 1 học viên có thể không gia hạn ›');
    await tester.scrollUntilVisible(riskButton, 200,
        scrollable: find.byType(Scrollable).first);
    expect(riskButton, findsOneWidget);
    await tester.tap(riskButton);
    await tester.pumpAndSettle();
    expect(find.text('Nguyễn An'), findsOneWidget);
    expect(find.text('XEM HỒ SƠ'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(riskButton, findsOneWidget);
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
        tester.getBottomLeft(find.text('hoàn thành challenge tháng này')).dy;
    expect(weekly, lessThanOrEqualTo(challenge));
    expect(find.text('2'), findsWidgets);
    expect(find.text('2 ›'), findsNothing);
    await tester.scrollUntilVisible(find.byType(HvpSubNav), 250,
        scrollable: find.byType(Scrollable).first);
    final dashboardWidth =
        tester.getSize(find.byType(AdminDashboardScreen)).width;
    final tabRect = tester.getRect(find.byType(HvpSubNav));
    expect(tabRect.width, dashboardWidth - 32);
    expect(tabRect.left, 16);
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
