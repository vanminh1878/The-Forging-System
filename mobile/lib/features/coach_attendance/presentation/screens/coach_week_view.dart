import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../schedule/domain/schedule_dates.dart';
import '../../../schedule/presentation/providers/schedule_providers.dart'
    show scheduleTodayProvider;
import '../../../schedule/presentation/widgets/period_header.dart';
import '../../domain/coach_session.dart';
import '../coach_attendance_providers.dart';
import '../widgets/coach_session_card.dart';
import '../widgets/day_count_strip.dart';

/// "Lịch tuần": pick a weekday and see its sessions (ATT-10).
class CoachWeekView extends ConsumerWidget {
  const CoachWeekView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(coachWeekDayProvider);
    final notifier = ref.read(coachWeekDayProvider.notifier);
    final today = ref.watch(scheduleTodayProvider);
    final provider = coachWeekSessionsProvider(weekStart(selected));
    final async = ref.watch(provider);
    final all = async.valueOrNull ?? const <CoachSession>[];
    final counts = <String, int>{};
    for (final s in all.where((s) => !s.isCancelled)) {
      counts[s.date] = (counts[s.date] ?? 0) + 1;
    }
    final week = CoachDaySummary.of(all);

    return HvpRefresh(
      onRefresh: () => ref.refresh(provider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: HvpLayout.tabPagePadding,
        children: <Widget>[
          PeriodHeader(
            title: weekRangeLabel(selected),
            todayLabel: 'Tuần này',
            onPrev: () => notifier.shiftWeek(-1),
            onNext: () => notifier.shiftWeek(1),
            onToday: notifier.goToday,
          ),
          DayCountStrip(
            days: weekDays(selected),
            counts: counts,
            selected: selected,
            today: today,
            onSelect: notifier.select,
          ),
          if (async.hasValue) ...<Widget>[
            const SizedBox(height: 8),
            Text(
                '${week.sessions} buổi · ${week.learners} lượt học viên trong tuần',
                style: context.txt.caption,
                textAlign: TextAlign.center),
          ],
          SectionHeader(
            title:
                '${weekdayLong(selected.weekday)} ${formatDayMonth(selected)}',
            icon: HvpIcons.event,
          ),
          ...async.when(
            skipLoadingOnRefresh: true,
            skipLoadingOnReload: true,
            loading: () =>
                const <Widget>[SizedBox(height: 360, child: ShimmerList())],
            error: (error, _) => <Widget>[
              ErrorState.fromError(error,
                  onRetry: () => ref.invalidate(provider)),
            ],
            data: (sessions) {
              final day = sessions
                  .where((s) => s.date == isoDay(selected))
                  .toList(growable: false);
              if (day.isEmpty) {
                final onToday = isoDay(selected) == isoDay(today);
                return <Widget>[
                  EmptyState(
                    icon: HvpIcons.calendar,
                    title: 'Không có buổi dạy nào',
                    message: 'Chọn ngày khác trên thanh tuần.',
                    actionLabel: onToday ? 'Tải lại' : 'Về hôm nay',
                    onAction: onToday
                        ? () => ref.invalidate(provider)
                        : notifier.goToday,
                  ),
                ];
              }
              return <Widget>[
                for (final session in day)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: CoachSessionCard(
                      session: session,
                      onTap: () => context.push(
                          CoachPaths.session(session.sessionId, session.date)),
                    ),
                  ),
              ];
            },
          ),
        ],
      ),
    );
  }
}
