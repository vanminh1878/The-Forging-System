import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';

import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../schedule/presentation/providers/schedule_providers.dart'
    show scheduleTodayProvider;
import '../../domain/coach_session.dart';
import '../coach_attendance_providers.dart';
import '../widgets/coach_session_card.dart';
import '../widgets/day_summary_card.dart';

/// "Hôm nay": the day's summary and one card per session (ATT-09).
class CoachTodayView extends ConsumerWidget {
  const CoachTodayView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(scheduleTodayProvider);
    final provider = coachDaySessionsProvider(today);
    return AsyncBody<List<CoachSession>>(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      builder: (context, sessions) => HvpRefresh(
        onRefresh: () => ref.refresh(provider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: HvpLayout.tabPagePadding,
          children: <Widget>[
            if (sessions.isEmpty)
              EmptyState(
                icon: HvpIcons.calendar,
                title: 'Hôm nay không có buổi nào',
                message: 'Các buổi bạn phụ trách sẽ hiện ở đây.',
                actionLabel: 'Tải lại',
                onAction: () => ref.invalidate(provider),
              )
            else ...<Widget>[
              DaySummaryCard(day: today, summary: CoachDaySummary.of(sessions)),
              for (final session in sessions) ...<Widget>[
                const SizedBox(height: 12),
                CoachSessionCard(
                  session: session,
                  onTap: () => context.push(
                      CoachPaths.session(session.sessionId, session.date)),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
