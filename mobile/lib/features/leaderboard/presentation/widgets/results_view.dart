import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../../core/widgets/hvp_filter_chip.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../domain/leaderboard_rules.dart';
import '../../domain/season_results.dart';
import '../providers/leaderboard_providers.dart';
import 'member_row.dart';
import 'my_prize_card.dart';
import 'season_prizes_card.dart';

/// Results of the seasons that were closed: prizes and winners, newest first.
class ResultsView extends ConsumerWidget {
  const ResultsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncBody<List<SeasonSummary>>(
      value: ref.watch(seasonsProvider),
      onRetry: () => ref.invalidate(seasonsProvider),
      builder: (context, seasons) {
        final closed = closedSeasons(seasons);
        if (closed.isEmpty) {
          return SingleChildScrollView(
            child: EmptyState(
              icon: HvpIcons.history,
              title: 'Chưa có mùa giải kết thúc',
              message:
                  'Người trúng thưởng hiện ở đây sau khi mùa giải được chốt.',
              actionLabel: 'Xem mùa này',
              onAction: () => DefaultTabController.of(context).animateTo(0),
            ),
          );
        }
        final picked = ref.watch(pickedResultYearProvider);
        final year =
            closed.any((s) => s.year == picked) ? picked! : closed.first.year;
        return Column(
          // The season chips start at the left, like every filter row.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (closed.length > 1)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: <Widget>[
                    for (final s in closed)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: HvpFilterChip(
                          label: 'Mùa ${s.year}',
                          icon: HvpIcons.calendar,
                          selected: s.year == year,
                          onSelected: () => ref
                              .read(pickedResultYearProvider.notifier)
                              .state = s.year,
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(child: _SeasonResultsList(year: year)),
          ],
        );
      },
    );
  }
}

class _SeasonResultsList extends ConsumerWidget {
  const _SeasonResultsList({required this.year});

  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = seasonResultsProvider(year);
    return AsyncBody<SeasonResults>(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      builder: (context, results) => HvpRefresh(
        onRefresh: () => ref.refresh(provider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: <Widget>[
            if (results.me != null) ...<Widget>[
              MyPrizeCard(prize: results.me!),
              const SizedBox(height: 12),
            ],
            SeasonPrizesCard(season: results.season),
            const SizedBox(height: 16),
            if (results.items.isEmpty)
              const EmptyState(
                icon: HvpIcons.trophyBold,
                title: 'Không có người trúng thưởng',
                message: 'Mùa này không có học viên nào có DP.',
              )
            else ...<Widget>[
              IconLabel(
                icon: HvpIcons.medal,
                label: 'NGƯỜI TRÚNG THƯỞNG',
                style: context.txt.titleS,
              ),
              const SizedBox(height: 8),
              for (final (i, w) in results.items.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: MemberRow(
                    position: w.position,
                    fullName: w.fullName,
                    dpTotal: w.dpTotal,
                    avatarUrl: w.avatarUrl,
                    subtitle: w.prize,
                    isMe: w.isMe,
                  ).entrance(i),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
