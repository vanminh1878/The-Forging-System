import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../domain/rank_trial.dart';
import 'rank_trial_status_chip.dart';

/// One request in the examiner queue.
class RankTrialTile extends StatelessWidget {
  const RankTrialTile({super.key, required this.trial, required this.onTap});

  final RankTrial trial;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final standing = <String>[
      if (trial.dp != null) '${formatInt(trial.dp!)} DP',
      if (trial.monthsInRank != null)
        '${formatDecimal1(trial.monthsInRank!)} tháng ở hạng hiện tại',
    ].join(' · ');
    return HvpCard(
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Tooltip(
                  message: trial.memberName,
                  child: Text(
                    trial.memberName,
                    style: t.titleS,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 4),
                Text('Đăng ký lên ${trial.targetRankName}', style: t.body),
                if (standing.isNotEmpty) Text(standing, style: t.bodySmall),
                if (trial.requestedAt != null)
                  Text(
                    'Gửi ngày ${formatDate(trial.requestedAt!)}',
                    style: t.caption,
                  ),
                const SizedBox(height: 8),
                RankTrialStatusChip(status: trial.status),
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
