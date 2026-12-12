import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/rank_palette.dart';
import '../../../../core/design/spotlight.dart';
import '../../../../core/design/tape_divider.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../../core/widgets/fireworks.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/rank_badge.dart';
import '../../domain/rank_trial.dart';

/// Shown right after "Đạt": the learner has moved up a rank.
class RankTrialPromotedView extends StatelessWidget {
  const RankTrialPromotedView({
    super.key,
    required this.trial,
    required this.onDone,
  });

  final RankTrial trial;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final palette = RankPalette.of(trial.targetRankOrder);
    final numeral = kRomanNumerals[trial.targetRankOrder.clamp(1, 7) - 1];
    return Stack(
      children: <Widget>[
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const _LitTitle(),
                const SizedBox(height: 20),
                RankBadge(rankOrder: trial.targetRankOrder, size: 160),
                const SizedBox(height: 16),
                Text(
                  trial.memberName.toUpperCase(),
                  style: t.displayM,
                  textAlign: TextAlign.center,
                ),
                IconLabel(
                  icon: HvpIcons.medal,
                  iconColor: palette.mid,
                  iconSize: 22,
                  label: trial.targetRankName.toUpperCase(),
                  style: t.titleM.copyWith(color: palette.mid),
                ),
                const SizedBox(height: 14),
                const RopeLine(),
                const SizedBox(height: 8),
                IconLabel(
                  icon: HvpIcons.bellFill,
                  label:
                      'Đã nâng lên hạng $numeral và gửi thông báo cho học viên.',
                ),
                const SizedBox(height: 24),
                HvpButton.primary(
                  label: 'Về danh sách',
                  icon: HvpIcons.list,
                  expand: true,
                  onPressed: onDone,
                ),
              ],
            ),
          ),
        ),
        if (hvpEntranceEnabled) const Positioned.fill(child: Fireworks()),
      ],
    );
  }
}

/// "THĂNG CẤP" standing in the pool of light of the ceiling lamps.
class _LitTitle extends StatelessWidget {
  const _LitTitle();

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return SizedBox(
      height: HvpSpotlight.designHeight,
      width: double.infinity,
      child: Stack(
        children: <Widget>[
          const Positioned.fill(child: HvpSpotlight()),
          Positioned(
            left: 0,
            right: 0,
            top: HvpSpotlight.frameTop,
            bottom: 0,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: <Widget>[
                  const IconLabel(
                    icon: HvpIcons.celebration,
                    label: 'CHÚC MỪNG',
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(HvpIcons.trendingUp, color: c.gold, size: 44),
                      const SizedBox(width: 8),
                      Text(
                        'THĂNG CẤP',
                        style: t.displayL.copyWith(color: c.gold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
