import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_sub_nav.dart';
import '../../domain/leaderboard_admin.dart';
import '../../domain/leaderboard_admin_rules.dart';
import '../leaderboard_admin_providers.dart';
import '../widgets/prize_form.dart';
import '../widgets/winners_view.dart';

/// Prizes and winners of one season. A season that can still be created shows
/// the empty prize form only.
class AdminSeasonDetailScreen extends ConsumerWidget {
  const AdminSeasonDetailScreen({super.key, required this.year});

  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentYear = ref.watch(leaderboardYearProvider);
    return Scaffold(
      appBar: HvpAppBar(title: 'Mùa $year', titleIcon: HvpIcons.trophy),
      body: SafeArea(
        top: false,
        child: AsyncBody<List<AdminSeason>>(
          value: ref.watch(adminSeasonsProvider),
          onRetry: () => ref.invalidate(adminSeasonsProvider),
          builder: (context, seasons) {
            final found = seasons.where((s) => s.year == year);
            if (found.isEmpty) {
              if (creatableYears(seasons, currentYear).contains(year)) {
                return PrizeForm(key: ValueKey<int>(year), year: year);
              }
              return EmptyState(
                icon: HvpIcons.trophyBold,
                title: 'Không có mùa giải này',
                message: 'Chỉ tạo được mùa của năm nay hoặc năm sau.',
                actionLabel: 'Quay lại',
                onAction: () => Navigator.of(context).maybePop(),
              );
            }
            return HvpSubTabs(
              items: const <HvpSubNavItem>[
                HvpSubNavItem(label: 'Phần thưởng', icon: HvpIcons.gift),
                HvpSubNavItem(label: 'Trúng thưởng', icon: HvpIcons.medal),
              ],
              children: <Widget>[
                PrizeForm(
                  key: ValueKey<int>(year),
                  year: year,
                  season: found.first,
                ),
                WinnersView(year: year),
              ],
            );
          },
        ),
      ),
    );
  }
}
