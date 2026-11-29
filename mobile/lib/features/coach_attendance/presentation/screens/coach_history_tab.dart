import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_filter_chip.dart';
import '../../../../core/widgets/hvp_pagination_bar.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../core/widgets/stat_tile.dart';
import '../../../schedule/presentation/providers/schedule_providers.dart'
    show scheduleTodayProvider;
import '../../domain/history.dart';
import '../coach_attendance_providers.dart';
import '../widgets/history_tile.dart';

/// "Lịch sử": the reviews I recorded, filtered by status and date (ATT-14).
class CoachHistoryTab extends ConsumerWidget {
  const CoachHistoryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(coachHistoryQueryProvider);
    final notifier = ref.read(coachHistoryQueryProvider.notifier);
    final provider = coachHistoryProvider(query);
    final async = ref.watch(provider);
    final from = query.from;
    final to = query.to;

    return HvpRefresh(
      onRefresh: () => ref.refresh(provider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: HvpLayout.tabPagePadding,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              for (final status in HistoryStatus.values)
                HvpFilterChip(
                  label: status.label,
                  icon: _icon(status),
                  selected: status == query.status,
                  onSelected: () => notifier.setStatus(status),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: HvpButton.secondary(
                  label: from == null ? 'Từ ngày' : formatDay(from),
                  icon: HvpIcons.eventStart,
                  small: true,
                  expand: true,
                  onPressed: () => _pickDay(context, ref, query, isFrom: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: HvpButton.secondary(
                  label: to == null ? 'Đến ngày' : formatDay(to),
                  icon: HvpIcons.eventEnd,
                  small: true,
                  expand: true,
                  onPressed: () => _pickDay(context, ref, query, isFrom: false),
                ),
              ),
            ],
          ),
          if (from != null || to != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => notifier.setRange(null, null),
                icon: const Icon(HvpIcons.close, size: 18),
                label: const Text('Bỏ lọc ngày'),
              ),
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
                          label: 'Lượt chấm',
                          value: page.total,
                          animate: false)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: StatTile(
                          label: 'DP đã cấp', value: page.dp, animate: false)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: StatTile(
                          label: 'Thái độ',
                          value: page.attitude,
                          animate: false)),
                ],
              ),
              const SizedBox(height: 12),
              if (page.items.isEmpty)
                EmptyState(
                  icon: HvpIcons.history,
                  title: query.hasFilter
                      ? 'Không có lượt chấm nào khớp bộ lọc'
                      : 'Bạn chưa chấm lượt nào',
                  actionLabel: query.hasFilter ? 'Xoá bộ lọc' : 'Tải lại',
                  onAction: query.hasFilter
                      ? notifier.clear
                      : () => ref.invalidate(provider),
                )
              else
                for (final entry in page.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: CoachHistoryTile(
                      entry: entry,
                      onTap: () => context.push(CoachPaths.session(
                          entry.sessionId,
                          toIsoDate(toVietnamTime(entry.startsAt)))),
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
    );
  }

  /// `dd/MM/yyyy` of a date-only value.
  static String formatDay(DateTime day) => formatCalendarDate(toIsoDate(day));

  /// One end of the period (calendar or typed input). Picking one end past the
  /// other moves the other with it, so the range is never reversed.
  Future<void> _pickDay(BuildContext context, WidgetRef ref, HistoryQuery query,
      {required bool isFrom}) async {
    final today = ref.read(scheduleTodayProvider);
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
    final current = (isFrom ? query.from : query.to) ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: local(current),
      firstDate: DateTime(2025),
      lastDate: local(today),
      helpText: isFrom ? 'Chấm từ ngày' : 'Chấm đến ngày',
    );
    if (picked == null) return;
    final day = DateTime.utc(picked.year, picked.month, picked.day);
    var from = isFrom ? day : query.from;
    var to = isFrom ? query.to : day;
    if (from != null && to != null && from.isAfter(to)) {
      from = day;
      to = day;
    }
    ref.read(coachHistoryQueryProvider.notifier).setRange(from, to);
  }

  static IconData _icon(HistoryStatus status) => switch (status) {
        HistoryStatus.all => HvpIcons.all,
        HistoryStatus.passed => HvpIcons.checkCircle,
        HistoryStatus.failed => HvpIcons.xCircle,
        HistoryStatus.absent => HvpIcons.personOff,
      };
}
