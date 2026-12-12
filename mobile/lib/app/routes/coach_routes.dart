import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/hvp_icons.dart';
import '../../features/auth/domain/auth_user.dart';
import '../../features/class_admin/presentation/screens/class_detail_screen.dart';
import '../../features/class_admin/presentation/screens/coach_classes_screen.dart';
import '../../features/coach_attendance/presentation/screens/coach_history_tab.dart';
import '../../features/coach_attendance/presentation/screens/coach_session_screen.dart';
import '../../features/coach_attendance/presentation/screens/coach_today_tab.dart';
import '../../features/coach_challenges/presentation/challenge_review_tab.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/notifications/presentation/notification_target.dart';
import '../../features/notifications/presentation/widgets/notification_bell.dart';
import '../../features/rank_trial/domain/rank_trial.dart';
import '../../features/rank_trial/presentation/screens/rank_trial_detail_screen.dart';
import '../../features/rank_trial/presentation/screens/rank_trial_queue_screen.dart';
import '../route_paths.dart';
import '../shell/shell_tab.dart';

/// Coach routes (tabs: Hôm nay, Lớp & bài học, Challenge, Rank Trial, Lịch sử).
/// Replace a tab's `builder` with the feature screen when it is implemented.
List<RouteBase> coachRoutes() => <RouteBase>[
      roleShellRoute(
        role: AppRole.coach,
        actions: const <Widget>[
          NotificationBell(inboxPath: CoachPaths.notifications)
        ],
        tabs: <ShellTab>[
          ShellTab(
            path: CoachPaths.today,
            label: 'Hôm nay',
            icon: HvpIcons.calendar,
            activeIcon: HvpIcons.calendarFill,
            builder: (_) => const CoachTodayTab(),
          ),
          ShellTab(
            path: CoachPaths.classes,
            label: 'Lớp & bài học',
            icon: HvpIcons.book,
            activeIcon: HvpIcons.bookFill,
            builder: (_) => const CoachClassesScreen(),
          ),
          ShellTab(
            path: CoachPaths.challenge,
            label: 'Challenge',
            icon: HvpIcons.flag,
            activeIcon: HvpIcons.flagFill,
            builder: (_) => const ChallengeReviewTab(),
          ),
          ShellTab(
            path: CoachPaths.rankTrial,
            label: 'Rank Trial',
            icon: HvpIcons.trophyBold,
            activeIcon: HvpIcons.trophy,
            builder: (_) =>
                const RankTrialQueueScreen(audience: RankTrialAudience.coach),
          ),
          ShellTab(
            path: CoachPaths.history,
            label: 'Lịch sử',
            icon: HvpIcons.history,
            activeIcon: HvpIcons.historyFill,
            builder: (_) => const CoachHistoryTab(),
          ),
        ],
      ),
      GoRoute(
        path: CoachPaths.sessionPattern,
        builder: (context, state) => CoachSessionScreen(
          sessionId: state.pathParameters['id']!,
          date: state.uri.queryParameters['date'],
        ),
      ),
      GoRoute(
        path: CoachPaths.rankTrialDetailPattern,
        builder: (context, state) => RankTrialDetailScreen(
            trialId: state.pathParameters['id']!,
            audience: RankTrialAudience.coach),
      ),
      GoRoute(
        path: CoachPaths.classDetailPattern,
        builder: (context, state) => ClassDetailScreen(
            classId: state.pathParameters['id']!, readOnly: true),
      ),
      GoRoute(
        path: CoachPaths.notifications,
        builder: (context, state) => const NotificationsScreen(
            enableIndividualRead: false,
            targetForEvent: coachNotificationTarget),
      ),
    ];
