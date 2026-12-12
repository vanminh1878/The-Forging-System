import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/rank_palette.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/rank_badge.dart';
import '../../domain/rank_trial.dart';
import 'rank_trial_status_chip.dart';

/// One learner further down the queue.
class RankTrialTile extends StatelessWidget {
  const RankTrialTile({
    super.key,
    required this.trial,
    required this.number,
    required this.waitingDays,
    required this.onTap,
  });

  final RankTrial trial;

  /// Position in the queue, 1 is first.
  final int number;
  final int? waitingDays;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return HvpCard(
      onTap: onTap,
      accent: RankPalette.of(trial.targetRankOrder).mid,
      child: Row(
        children: <Widget>[
          RankBadge(rankOrder: trial.targetRankOrder, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Tooltip(
                  message: trial.memberName,
                  child: Text(
                    '${number.toString().padLeft(2, '0')} · '
                    '${trial.memberName.toUpperCase()}',
                    style: t.titleS,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: <Widget>[
                    if (trial.dp != null)
                      IconLabel(
                        icon: HvpIcons.lightning,
                        label: '${formatInt(trial.dp!)} DP',
                      ),
                    if (waitingDays != null)
                      IconLabel(
                        icon: HvpIcons.hourglass,
                        label: 'Chờ $waitingDays ngày',
                      ),
                  ],
                ),
                // "Waiting" is the normal case here and is not repeated.
                if (trial.status != RankTrialStatus.pending) ...<Widget>[
                  const SizedBox(height: 6),
                  RankTrialStatusChip(status: trial.status),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(HvpIcons.caretRight, color: c.textMuted),
        ],
      ),
    );
  }
}
