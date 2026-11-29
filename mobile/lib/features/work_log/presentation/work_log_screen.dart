import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/design/hvp_icons.dart';
import '../../../core/design/hvp_layout.dart';
import '../../../core/widgets/day_range_filter.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state.dart';
import '../../../core/widgets/hvp_app_bar.dart';
import '../../../core/widgets/hvp_filter_chip.dart';
import '../../../core/widgets/hvp_pagination_bar.dart';
import '../../../core/widgets/hvp_refresh.dart';
import '../../../core/widgets/shimmer_box.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../schedule/presentation/providers/schedule_providers.dart'
    show scheduleTodayProvider;
import '../domain/work_log.dart';
import 'widgets/work_log_card.dart';
import 'work_log_providers.dart';

/// "Nhật ký tập luyện": every session I trained or missed (ATT-15).
class WorkLogScreen extends ConsumerWidget {
  const WorkLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(workLogQueryProvider);
    final notifier = ref.read(workLogQueryProvider.notifier);
    final provider = workLogProvider(query);
    final async = ref.watch(provider);

    return Scaffold(
      appBar:
          const HvpAppBar(title: 'Nhật ký tập luyện', titleIcon: HvpIcons.list),
      body: HvpRefresh(
        onRefresh: () => ref.refresh(provider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: HvpLayout.tabPagePadding,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                for (final status in WorkLogStatus.values)
                  HvpFilterChip(
                    label: status.label,
                    icon: _icon(status),
                    selected: status == query.status,
                    onSelected: () => notifier.setStatus(status),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            DayRangeFilter(
              from: query.from,
              to: query.to,
              lastDay: ref.watch(scheduleTodayProvider),
              fromHelp: 'Tập từ ngày',
              toHelp: 'Tập đến ngày',
              onChanged: notifier.setRange,
            ),
            const SizedBox(height: 12),
            ...async.when(
              skipLoadingOnRefresh: true,
              skipLoadingOnReload: true,
              loading: () =>
                  const <Widget>[SizedBox(height: 360, child: ShimmerList())],
              error: (error, _) => <Widget>[
                ErrorState.fromError(error,
                    onRetry: () => ref.invalidate(provider)),
              ],
              data: (page) => <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                        child: StatTile(
                            label: 'Buổi đạt',
                            value: page.passed,
                            animate: false)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: StatTile(
                            label: 'DP', value: page.dp, animate: false)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: StatTile(
                            label: 'Marks', value: page.marks, animate: false)),
                  ],
                ),
                const SizedBox(height: 12),
                if (page.items.isEmpty)
                  EmptyState(
                    icon: HvpIcons.list,
                    title: query.hasFilter
                        ? 'Không có buổi nào khớp bộ lọc'
                        : 'Chưa có buổi tập nào',
                    message: query.hasFilter
                        ? null
                        : 'Buổi bạn check-in sẽ được ghi lại ở đây.',
                    actionLabel:
                        query.hasFilter ? 'Xoá bộ lọc' : 'Xem lịch tập',
                    onAction: query.hasFilter
                        ? notifier.clear
                        : () => context.go(StudentPaths.schedule),
                  )
                else
                  for (final entry in page.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: WorkLogCard(
                        entry: entry,
                        onTap: () =>
                            context.push(StudentPaths.session(entry.sessionId)),
                      ),
                    ),
                HvpPaginationBar(
                  page: page.page,
                  totalPages: page.totalPages,
                  onPageChanged: notifier.setPage,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static IconData _icon(WorkLogStatus status) => switch (status) {
        WorkLogStatus.all => HvpIcons.all,
        WorkLogStatus.awaiting => HvpIcons.hourglass,
        WorkLogStatus.passed => HvpIcons.checkCircle,
        WorkLogStatus.failed => HvpIcons.xCircle,
        WorkLogStatus.absent => HvpIcons.personOff,
      };
}
