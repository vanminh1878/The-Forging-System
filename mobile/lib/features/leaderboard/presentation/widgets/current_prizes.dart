import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../providers/leaderboard_providers.dart';
import 'season_prizes_card.dart';

/// The prizes at stake this season, loaded beside the board so that a failure
/// here never hides the ranking.
class CurrentPrizes extends ConsumerWidget {
  const CurrentPrizes({super.key, required this.year});

  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(seasonsProvider).when(
          skipLoadingOnRefresh: true,
          loading: () => const ShimmerBox(height: 96),
          error: (_, __) => HvpCard(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Không tải được phần thưởng.',
                    style: context.txt.bodySmall,
                  ),
                ),
                HvpButton.ghost(
                  label: 'Tải lại',
                  small: true,
                  onPressed: () => ref.invalidate(seasonsProvider),
                ),
              ],
            ),
          ),
          data: (seasons) {
            final current = seasons.where((s) => s.year == year);
            if (current.isEmpty) return const SizedBox.shrink();
            return SeasonPrizesCard(season: current.first);
          },
        );
  }
}
