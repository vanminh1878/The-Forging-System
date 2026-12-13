import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/hvp_icons.dart';
import '../../core/widgets/hvp_sub_nav.dart';
import '../../features/auth/domain/auth_user.dart';
import '../../features/branch_admin/presentation/screens/admin_settings_page.dart';
import '../../features/audit_logs/presentation/audit_logs_screen.dart';
import '../../features/settings/presentation/app_version_settings_screen.dart';
import '../../features/settings/presentation/config_history_screen.dart';
import '../../features/admin_points/presentation/admin_points_adjustment_screen.dart';
import '../../features/settings/presentation/rank_configuration_screen.dart';
import '../../features/branch_admin/presentation/screens/branch_list_screen.dart';
import '../../features/armory_admin/presentation/screens/admin_armory_management_screen.dart';
import '../../features/armory_admin/presentation/screens/admin_armory_reward_form_screen.dart';
import '../../features/armory_admin/presentation/screens/admin_armory_tiers_screen.dart';
import '../../features/armory_admin/presentation/screens/admin_redemption_history_screen.dart';
import '../../features/class_admin/presentation/screens/class_detail_screen.dart';
import '../../features/class_admin/presentation/screens/class_list_screen.dart';
import '../../features/courses/presentation/admin/admin_course_screen.dart';
import '../../features/courses/presentation/admin/admin_courses_tab.dart';
import '../../features/courses/presentation/admin/admin_lesson_form_screen.dart';
import '../../features/leaderboard_admin/presentation/screens/admin_season_detail_screen.dart';
import '../../features/leaderboard_admin/presentation/screens/admin_seasons_screen.dart';
import '../../features/reception_memberships/presentation/screens/admin_renewal_requests_screen.dart';
import '../../features/admin_challenges/presentation/admin_challenge_form_screen.dart';
import '../../features/admin_challenges/presentation/admin_challenges_screen.dart';
import '../../features/admin_dashboard/presentation/admin_dashboard_screen.dart';
import '../../features/notifications/presentation/widgets/notification_bell.dart';
import '../../features/notifications_admin/presentation/screens/admin_notifications_tab.dart';
import '../../features/notifications_admin/presentation/screens/broadcast_screen.dart';
import '../../features/notifications_admin/presentation/screens/template_edit_screen.dart';
import '../../features/notifications_admin/presentation/screens/template_list_screen.dart';
import '../../features/rank_trial/domain/rank_trial.dart';
import '../../features/rank_trial/presentation/screens/rank_trial_detail_screen.dart';
import '../../features/rank_trial/presentation/screens/rank_trial_queue_screen.dart';
import '../../features/staff/presentation/screens/staff_directory_screen.dart';
import '../route_paths.dart';
import '../shell/shell_tab.dart';

/// Admin routes (tabs: Dashboard, Thành viên, Đào tạo, Thử thách, Thông báo, Cấu hình).
/// Replace a tab's `builder` with the feature screen when it is implemented.
List<RouteBase> adminRoutes() => <RouteBase>[
      roleShellRoute(
        role: AppRole.admin,
        actions: const <Widget>[
          NotificationBell(
              inboxPath: AdminPaths.notifications, inboxIsTab: true)
        ],
        tabs: <ShellTab>[
          ShellTab(
            path: AdminPaths.dashboard,
            label: 'Dashboard',
            icon: HvpIcons.chart,
            activeIcon: HvpIcons.chartFill,
            builder: (_) => const AdminDashboardScreen(),
          ),
          ShellTab(
            path: AdminPaths.members,
            label: 'Thành viên',
            title: 'Nhân sự',
            icon: HvpIcons.users,
            activeIcon: HvpIcons.usersFill,
            builder: (_) => const StaffDirectoryScreen(),
          ),
          ShellTab(
            path: AdminPaths.training,
            label: 'Đào tạo',
            title: 'Đào tạo',
            icon: HvpIcons.book,
            activeIcon: HvpIcons.bookFill,
            builder: (_) => const HvpSubTabs(
              items: <HvpSubNavItem>[
                HvpSubNavItem(label: 'Lớp học', icon: HvpIcons.book),
                HvpSubNavItem(label: 'Giáo án', icon: HvpIcons.lesson),
              ],
              children: <Widget>[ClassListScreen(), AdminCoursesTab()],
            ),
          ),
          ShellTab(
            path: AdminPaths.challenges,
            label: 'Thử thách',
            icon: HvpIcons.flag,
            activeIcon: HvpIcons.flagFill,
            builder: (_) => const AdminChallengesScreen(),
          ),
          ShellTab(
            path: AdminPaths.notifications,
            label: 'Thông báo',
            icon: HvpIcons.megaphone,
            activeIcon: HvpIcons.megaphoneFill,
            builder: (_) => const AdminNotificationsTab(),
          ),
          ShellTab(
            path: AdminPaths.settings,
            label: 'Cấu hình',
            title: 'Cấu hình hệ thống',
            icon: HvpIcons.gear,
            activeIcon: HvpIcons.gearFill,
            builder: (_) => const AdminSettingsPage(),
          ),
        ],
      ),
      // ---- pushed screens (full screen, outside the shell) ----
      GoRoute(
        path: AdminPaths.pointsAdjustment,
        builder: (context, state) => const AdminPointsAdjustmentScreen(),
      ),
      GoRoute(
        path: AdminPaths.rankConfiguration,
        builder: (context, state) => const RankConfigurationScreen(),
      ),
      GoRoute(
        path: AdminPaths.rankTrials,
        builder: (context, state) =>
            const RankTrialQueueScreen(audience: RankTrialAudience.admin),
      ),
      GoRoute(
        path: AdminPaths.rankTrialDetailPattern,
        builder: (context, state) => RankTrialDetailScreen(
            trialId: state.pathParameters['id']!,
            audience: RankTrialAudience.admin),
      ),
      GoRoute(
        path: AdminPaths.classDetailPattern,
        builder: (context, state) =>
            ClassDetailScreen(classId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AdminPaths.coursePattern,
        builder: (context, state) =>
            AdminCourseScreen(courseId: state.pathParameters['courseId']!),
      ),
      GoRoute(
        path: AdminPaths.lessonCreatePattern,
        builder: (context, state) =>
            AdminLessonFormScreen(courseId: state.pathParameters['courseId']!),
      ),
      GoRoute(
        path: AdminPaths.lessonEditPattern,
        builder: (context, state) => AdminLessonFormScreen(
          courseId: state.pathParameters['courseId']!,
          lessonNo: int.tryParse(state.pathParameters['lessonNo'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: AdminPaths.branches,
        builder: (context, state) => const BranchListScreen(),
      ),
      GoRoute(
        path: AdminPaths.leaderboard,
        builder: (context, state) => const AdminSeasonsScreen(),
      ),
      GoRoute(
        path: AdminPaths.leaderboardSeasonPattern,
        builder: (context, state) => AdminSeasonDetailScreen(
          year: int.tryParse(state.pathParameters['year'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: AdminPaths.appVersion,
        builder: (context, state) => const AppVersionSettingsScreen(),
      ),
      GoRoute(
        path: AdminPaths.configHistory,
        builder: (context, state) => const ConfigHistoryScreen(),
      ),
      GoRoute(
        path: AdminPaths.auditLogs,
        builder: (context, state) => const AuditLogsScreen(),
      ),
      GoRoute(
        path: AdminPaths.renewalRequests,
        builder: (context, state) => const AdminRenewalRequestsScreen(),
      ),
      GoRoute(
        path: AdminPaths.armory,
        builder: (context, state) => const AdminArmoryManagementScreen(),
      ),
      GoRoute(
        path: AdminPaths.armoryHistory,
        builder: (context, state) => const AdminRedemptionHistoryScreen(),
      ),
      GoRoute(
        path: AdminPaths.armoryRewards,
        builder: (context, state) => AdminArmoryManagementScreen(
          initialTab: 1,
          initialTierCode: state.uri.queryParameters['tierCode'],
        ),
      ),
      GoRoute(
        path: AdminPaths.armoryTierCreate,
        builder: (context, state) => const AdminArmoryTiersScreen(),
      ),
      GoRoute(
        path: AdminPaths.armoryRewardCreate,
        builder: (context, state) => const AdminArmoryRewardFormScreen(),
      ),
      GoRoute(
        path: AdminPaths.challengeCreate,
        builder: (context, state) => const AdminChallengeFormScreen(),
      ),
      GoRoute(
        path: AdminPaths.challengeEditPattern,
        builder: (context, state) => AdminChallengeFormScreen(
          challengeId: state.pathParameters['challengeId'],
        ),
      ),
      GoRoute(
        path: AdminPaths.notificationBroadcast,
        builder: (context, state) => const BroadcastScreen(),
      ),
      GoRoute(
        path: AdminPaths.notificationTemplates,
        builder: (context, state) => const TemplateListScreen(),
      ),
      GoRoute(
        path: AdminPaths.notificationTemplatePattern,
        builder: (context, state) =>
            TemplateEditScreen(eventType: state.pathParameters['event']!),
      ),
    ];
