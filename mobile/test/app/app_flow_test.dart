import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/app/hvp_app.dart';
import 'package:hvp_forging/core/design/hvp_icons.dart';
import 'package:hvp_forging/core/design/hvp_text_styles.dart';
import 'package:hvp_forging/core/design/theme_mode_controller.dart';
import 'package:hvp_forging/core/storage/storage_providers.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/core/widgets/entrance.dart';
import 'package:hvp_forging/core/widgets/hvp_button.dart';
import 'package:hvp_forging/core/widgets/hvp_app_bar.dart';
import 'package:hvp_forging/core/widgets/hvp_nav_bar.dart';
import 'package:hvp_forging/features/auth/domain/auth_user.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_providers.dart';
import 'package:hvp_forging/features/admin_challenges/domain/admin_challenge.dart';
import 'package:hvp_forging/features/admin_challenges/presentation/admin_challenge_providers.dart';
import 'package:hvp_forging/features/admin_challenges/presentation/admin_challenges_screen.dart';
import 'package:hvp_forging/features/admin_dashboard/domain/dashboard_summary.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/admin_dashboard_providers.dart';
import 'package:hvp_forging/features/reception_gifts/domain/staff_redemption.dart';
import 'package:hvp_forging/features/reception_gifts/presentation/staff_redemption_providers.dart';
import 'package:hvp_forging/features/auth/presentation/screens/login_screen.dart';
import 'package:hvp_forging/features/coach_attendance/presentation/coach_attendance_providers.dart';
import 'package:hvp_forging/features/fighter_record/presentation/providers/fighter_record_providers.dart';
import 'package:hvp_forging/features/home/domain/home_summary.dart';
import 'package:hvp_forging/features/home/presentation/home_providers.dart';
import 'package:hvp_forging/features/home/presentation/student_home_screen.dart';
import 'package:hvp_forging/features/membership/domain/membership_models.dart';
import 'package:hvp_forging/features/membership/presentation/providers/membership_providers.dart';
import 'package:hvp_forging/features/profile/presentation/providers/profile_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_auth_repository.dart';
import '../features/coach_attendance/fixtures.dart';
import '../features/fighter_record/fixtures.dart';
import '../features/profile/fixtures.dart';
import '../helpers/test_harness.dart';

class _FakeAdminChallengeRepository implements AdminChallengeRepository {
  @override
  Future<AdminChallengePage> list(
          {String? query,
          String? status,
          String? challengeType,
          String? context,
          int page = 1}) async =>
      const AdminChallengePage(
          items: <AdminChallenge>[], page: 1, totalPages: 1, total: 0);

  @override
  Future<AdminChallenge> detail(String id) => throw UnimplementedError();
  @override
  Future<void> create(ChallengeInput input) async {}
  @override
  Future<void> update(String id, ChallengeInput input, String reason) async {}
  @override
  Future<void> setEnabled(String id,
      {required bool enabled, required String reason}) async {}
}

class _FakeAdminDashboardRepository implements AdminDashboardRepository {
  @override
  Future<DashboardRiskPage> riskMembers(
          {String? query,
          String? branchId,
          int page = 1,
          List<String> branchIds = const []}) async =>
      DashboardRiskPage(
          items: const <DashboardRisk>[], page: page, totalPages: 1, total: 0);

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
      const DashboardSummary(
        activity: DashboardActivity(
            activeMembers: 0,
            attendedMembers: 0,
            attendanceRate: 0,
            weeklyActiveRate: 0,
            averageSessionsPerMember: 0,
            attendanceSeries: <DashboardAttendancePoint>[]),
        weeklyGoal: DashboardWeeklyGoal(
            membersAtGoal: 0,
            hitRate: 0,
            streakRetention:
                DashboardStreakRetention(weeks4: 0, weeks8: 0, weeks12: 0)),
        challenges: DashboardChallenges(
            completed: 0, participants: 0, completionRate: 0),
        rankDistribution: <DashboardRank>[],
        marks: DashboardMarks(
            issued: 0, redeemed: 0, circulating: 0, giftCostVnd: '0'),
        retention: DashboardRetention(
            renewalsCompleted: 0,
            renewalRequests: 0,
            renewalRate: 0,
            comebackMembers: 0),
        riskCount: 0,
        risks: <DashboardRisk>[],
        armory: DashboardArmory(
            pendingRedemptions: 0,
            deliveredRedemptions: 0,
            totalStock: 0,
            outOfStockRewards: 0,
            history: <DashboardRedemption>[]),
      );
}

class _FakeHomeRepository implements HomeRepository {
  @override
  Future<HomeSummary> summary() async => const HomeSummary(
        fullName: 'Học viên Home',
        dpBalance: 0,
        marksBalance: 0,
        rankName: null,
        rankOrder: null,
        nextRankThreshold: null,
        streakWeeks: 0,
        nextSession: null,
        openChallenges: <HomeChallenge>[],
      );
}

class _FakeHistoryRepository implements StaffRedemptionRepository {
  @override
  Future<StaffRedemptionPage> list(
          {String? status, String? query, int page = 1}) async =>
      StaffRedemptionPage(items: const [], page: page, totalPages: 1, total: 0);
  @override
  Future<void> approve(String redemptionId, {String? reason}) async =>
      throw StateError('read-only');
  @override
  Future<void> deliver(String redemptionId,
          {String? reason, String? evidenceUrl}) async =>
      throw StateError('read-only');
  @override
  Future<void> reject(String redemptionId, {required String reason}) async =>
      throw StateError('read-only');
}

Future<ProviderContainer> _pumpApp(
  WidgetTester tester,
  FakeAuthRepository repo, {
  Map<String, Object> prefsValues = const <String, Object>{},
}) async {
  HvpFonts.useGoogleFonts = false;
  hvpEntranceEnabled = false;
  usePhoneSurface(tester);
  SharedPreferences.setMockInitialValues(prefsValues);
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
        authRepositoryProvider.overrideWithValue(repo),
        coachAttendanceRepositoryProvider
            .overrideWithValue(FakeCoachAttendanceRepository()),
        adminChallengeRepositoryProvider
            .overrideWithValue(_FakeAdminChallengeRepository()),
        adminDashboardRepositoryProvider
            .overrideWithValue(_FakeAdminDashboardRepository()),
        staffRedemptionRepositoryProvider
            .overrideWithValue(_FakeHistoryRepository()),
        profileRepositoryProvider.overrideWithValue(FakeProfileRepository()),
        fighterRecordRepositoryProvider
            .overrideWithValue(FakeFighterRecordRepository()),
        homeRepositoryProvider.overrideWithValue(_FakeHomeRepository()),
        myMembershipProvider.overrideWith((ref) async => const MyMembership(
              memberStatus: MemberStatus.active,
              renewNotice: RenewNotice.noPackage,
            )),
      ],
      child: const HvpApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(HvpApp)));
}

Finder _navLabel(String label) =>
    find.descendant(of: find.byType(HvpNavBar), matching: find.text(label));

void main() {
  testWidgets('dashboard risk page replaces shell header and returns',
      (tester) async {
    await _pumpApp(
        tester, FakeAuthRepository(restored: makeUser(AppRole.admin)));
    await tester.tap(find.text('nguy cơ không gia hạn ›'));
    await tester.pumpAndSettle();
    expect(find.byType(HvpAppBar), findsOneWidget);
    expect(find.text('CÓ THỂ KHÔNG GIA HẠN'), findsOneWidget);
    expect(find.text('DASHBOARD'), findsNothing);
    expect(find.byType(HvpNavBar), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('DASHBOARD'), findsOneWidget);
    expect(find.byType(HvpNavBar), findsOneWidget);
  });
  testWidgets('admin dashboard opens read-only redemption history and returns',
      (tester) async {
    await _pumpApp(
        tester, FakeAuthRepository(restored: makeUser(AppRole.admin)));
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đơn quà chờ giao'));
    await tester.pumpAndSettle();
    expect(find.text('Lịch sử đổi quà'), findsOneWidget);
    expect(find.text('GIAO QUÀ'), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(
        find.text('Đây là bức tranh hoạt động của phòng tập.'), findsOneWidget);
  });

  testWidgets('without a session the app shows the login screen',
      (tester) async {
    await _pumpApp(tester, FakeAuthRepository());
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(HvpNavBar), findsNothing);
  });

  testWidgets('student lands on the 5-tab shell', (tester) async {
    await _pumpApp(
        tester, FakeAuthRepository(restored: makeUser(AppRole.student)));

    expect(find.byType(HvpNavBar), findsOneWidget);
    for (final label in <String>[
      'Trang chủ',
      'Lịch tập',
      'Check-in',
      'Armory',
      'Hồ sơ'
    ]) {
      expect(_navLabel(label), findsOneWidget, reason: label);
    }
    expect(find.byType(StudentHomeScreen), findsOneWidget);
  });

  testWidgets('student tabs keep working when switching', (tester) async {
    await _pumpApp(
        tester, FakeAuthRepository(restored: makeUser(AppRole.student)));

    await tester.tap(_navLabel('Hồ sơ'));
    await tester.pumpAndSettle();
    await tester.tap(_navLabel('Trang chủ'));
    await tester.pumpAndSettle();

    expect(find.text('Xin chào, Học viên Home'), findsOneWidget);
  });

  const staffTabs = <AppRole, List<String>>{
    AppRole.coach: <String>[
      'Hôm nay',
      'Lớp & bài học',
      'Challenge',
      'Rank Trial',
      'Lịch sử'
    ],
    AppRole.reception: <String>[
      'Check-in',
      'Gói tập',
      'Lớp học',
      'Kho quà',
      'Giao quà'
    ],
    AppRole.admin: <String>[
      'Dashboard',
      'Thành viên',
      'Đào tạo',
      'Thử thách',
      'Thông báo',
      'Cấu hình'
    ],
  };
  for (final entry in staffTabs.entries) {
    testWidgets('${entry.key.name} lands on its own shell', (tester) async {
      await _pumpApp(tester, FakeAuthRepository(restored: makeUser(entry.key)));
      for (final label in entry.value) {
        expect(_navLabel(label), findsOneWidget, reason: label);
      }
      // Coach and admin reach theme + logout through the app bar account button;
      // reception's button opens the Hồ sơ screen instead.
      final reception = entry.key == AppRole.reception;
      expect(find.byTooltip('Tài khoản'),
          reception ? findsNothing : findsOneWidget);
      expect(
          find.byTooltip('Hồ sơ'), reception ? findsOneWidget : findsNothing);
      expect(find.byTooltip('Thông báo'), findsOneWidget);
    });
  }

  for (final entry in staffTabs.entries) {
    testWidgets('${entry.key.name}: every tab shows exactly one header',
        (tester) async {
      await _pumpApp(tester, FakeAuthRepository(restored: makeUser(entry.key)));
      for (final label in entry.value) {
        await tester.tap(_navLabel(label));
        // Not pumpAndSettle: some tabs keep animating while their data loads.
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(AppBar), findsOneWidget, reason: label);
      }
    });
  }

  testWidgets(
      'reception: the top right button opens Hồ sơ, logout there returns to login',
      (tester) async {
    final repo = FakeAuthRepository(restored: makeUser(AppRole.reception));
    await _pumpApp(tester, repo);
    expect(_navLabel('Hồ sơ'), findsNothing);

    await tester.tap(find.byTooltip('Hồ sơ'));
    await tester.pumpAndSettle();
    expect(find.text('HỒ SƠ'), findsOneWidget);
    expect(find.byType(HvpNavBar), findsNothing);

    await tester.ensureVisible(find.text('ĐĂNG XUẤT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ĐĂNG XUẤT'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(HvpButton, 'ĐĂNG XUẤT').last);
    await tester.pumpAndSettle();

    expect(repo.logoutCalls, 1);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('the page stops above the bottom bar and the phone system bar',
      (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 48 * 3);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48 * 3);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await _pumpApp(
        tester, FakeAuthRepository(restored: makeUser(AppRole.student)));

    final screen =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final bar = tester.getRect(find.byType(HvpNavBar));
    expect(bar.bottom, lessThanOrEqualTo(screen - 48));
    // Whatever the tab shows ends where the bar begins.
    expect(tester.getRect(find.byType(StudentHomeScreen)).bottom,
        lessThanOrEqualTo(bar.top));
  });

  testWidgets('admin can open the Challenge tab from the six-item navigation',
      (tester) async {
    await _pumpApp(
        tester, FakeAuthRepository(restored: makeUser(AppRole.admin)));

    await tester.tap(_navLabel('Thử thách'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminChallengesScreen).hitTestable(), findsOneWidget);
  });

  testWidgets(
      'profile tab: account card, theme switch persists, logout returns to login',
      (tester) async {
    final repo = FakeAuthRepository(restored: makeUser(AppRole.student));
    final container = await _pumpApp(tester, repo);

    await tester.tap(_navLabel('Hồ sơ'));
    await tester.pumpAndSettle();
    expect(find.text('Người Dùng student'), findsOneWidget);
    expect(find.text('HỌC VIÊN'), findsOneWidget);
    expect(find.text('Thông tin cá nhân'.toUpperCase()), findsOneWidget);
    expect(find.text('Chi nhánh chính'), findsOneWidget);
    expect(find.text('Gói tập & gia hạn'), findsOneWidget);

    // Theme: dark by default, switch to light and check it was stored.
    expect(container.read(themeModeProvider), ThemeMode.dark);
    await tester.fling(find.byType(ListView).last, const Offset(0, -400), 1000);
    await tester.pumpAndSettle();
    await tester.tap(find.text('SÁNG'));
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(
        container
            .read(sharedPreferencesProvider)
            .getString(ThemeModeController.storageKey),
        'light');
    expect(find.text('HỆ THỐNG'), findsNothing);

    // Logout goes through a confirmation sheet.
    await tester.ensureVisible(find.text('ĐĂNG XUẤT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ĐĂNG XUẤT'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(HvpButton, 'ĐĂNG XUẤT').last);
    await tester.pumpAndSettle();

    expect(repo.logoutCalls, 1);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('stored theme preference is honoured on start', (tester) async {
    final container = await _pumpApp(
      tester,
      FakeAuthRepository(),
      prefsValues: <String, Object>{ThemeModeController.storageKey: 'light'},
    );
    expect(container.read(themeModeProvider), ThemeMode.light);
  });

  testWidgets('sign-in screen has the Sáng / Tối switch and it is remembered',
      (tester) async {
    final container = await _pumpApp(tester, FakeAuthRepository());
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(container.read(themeModeProvider), ThemeMode.dark);

    await tester.tap(find.byIcon(HvpIcons.sun));
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(
        container
            .read(sharedPreferencesProvider)
            .getString(ThemeModeController.storageKey),
        'light');
    expect(Theme.of(tester.element(find.byType(LoginScreen))).brightness,
        Brightness.light);

    await tester.tap(find.byIcon(HvpIcons.moon));
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(Theme.of(tester.element(find.byType(LoginScreen))).brightness,
        Brightness.dark);
  });

  test('ThemeModeController.parse only knows light and dark', () {
    expect(ThemeModeController.parse('light'), ThemeMode.light);
    expect(ThemeModeController.parse('dark'), ThemeMode.dark);
    // A legacy "system" preference falls back to dark.
    expect(ThemeModeController.parse('system'), ThemeMode.dark);
    expect(ThemeModeController.parse('nonsense'), ThemeMode.dark);
    expect(ThemeModeController.parse(null), ThemeMode.dark);
  });
}
