import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../leaderboard/domain/leaderboard.dart';
import '../../domain/leaderboard_admin.dart';
import '../../domain/leaderboard_admin_rules.dart';
import '../leaderboard_admin_providers.dart';
import '../widgets/season_status_chip.dart';

/// Admin list of leaderboard seasons.
class AdminSeasonsScreen extends ConsumerWidget {
  const AdminSeasonsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = ref.watch(leaderboardYearProvider);
    void open(int season) => context.push(AdminPaths.leaderboardSeason(season));
    return Scaffold(
      appBar: const HvpAppBar(
        title: 'Mùa giải xếp hạng',
        titleIcon: HvpIcons.trophy,
      ),
      body: SafeArea(
        top: false,
        child: AsyncBody<List<AdminSeason>>(
          value: ref.watch(adminSeasonsProvider),
          onRetry: () => ref.invalidate(adminSeasonsProvider),
          builder: (context, seasons) => HvpRefresh(
            onRefresh: () => ref.refresh(adminSeasonsProvider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: <Widget>[
                if (seasons.isEmpty)
                  EmptyState(
                    icon: HvpIcons.trophyBold,
                    title: 'Chưa có mùa giải',
                    message:
                        'Tạo mùa giải để công bố phần thưởng cho học viên.',
                    actionLabel: 'Tạo mùa $year',
                    onAction: () => open(year),
                  )
                else ...<Widget>[
                  for (final newYear in creatableYears(seasons, year))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: HvpButton.secondary(
                        label: 'Tạo mùa $newYear',
                        icon: HvpIcons.calendar,
                        expand: true,
                        onPressed: () => open(newYear),
                      ),
                    ),
                  for (final season in seasons)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _SeasonCard(
                        season: season,
                        onTap: () => open(season.year),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SeasonCard extends StatelessWidget {
  const _SeasonCard({required this.season, required this.onTap});

  final AdminSeason season;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return HvpCard(
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Mùa ${season.year}', style: t.titleM),
                const SizedBox(height: 6),
                SeasonStatusChip(status: season.status),
                const SizedBox(height: 6),
                Text(
                  'Phần thưởng: ${announcedPrizes(season.prizes)}/4 nhóm hạng',
                  style: t.bodySmall,
                ),
                if (season.status == SeasonStatus.closed)
                  Text(
                    '${season.winnersCount} người trúng thưởng · '
                    '${season.pendingCount} chưa trao',
                    style: t.bodySmall,
                  ),
              ],
            ),
          ),
          Icon(HvpIcons.caretRight, color: context.hvp.textMuted),
        ],
      ),
    );
  }
}
