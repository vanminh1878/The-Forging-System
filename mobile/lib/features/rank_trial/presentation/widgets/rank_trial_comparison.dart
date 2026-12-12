import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../domain/rank_trial.dart';

/// The learner's numbers against what the target rank asks for.
class RankTrialComparison extends StatelessWidget {
  const RankTrialComparison({
    super.key,
    required this.trial,
    required this.waitingDays,
    this.requirement,
  });

  final RankTrial trial;

  /// Null once the trial is decided.
  final int? waitingDays;

  /// Ladder entry of the target rank; null while unknown.
  final RankTrialRank? requirement;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final need = requirement;
    final rows = <Widget>[
      if (trial.dp != null)
        _Row(
          icon: HvpIcons.lightning,
          label: 'DP',
          value: formatInt(trial.dp!),
          required: need == null ? '—' : formatInt(need.dpThreshold),
        ),
      if (trial.monthsInRank != null)
        _Row(
          icon: HvpIcons.clock,
          label: 'Ở hạng',
          value: '${formatDecimal1(trial.monthsInRank!)} tháng',
          required: need == null
              ? '—'
              : need.minActiveMonths == 0
                  ? 'Không'
                  : '${need.minActiveMonths} tháng',
        ),
      if (waitingDays != null)
        _Row(
          icon: HvpIcons.hourglass,
          label: 'Đã chờ',
          value: '$waitingDays ngày',
          required: '—',
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return HvpCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Column(
        children: <Widget>[
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              IconLabel(icon: HvpIcons.userFill, label: 'THÍ SINH'),
              IconLabel(icon: HvpIcons.flagFill, label: 'YÊU CẦU'),
            ],
          ),
          for (final (index, row) in rows.indexed) ...<Widget>[
            if (index > 0) Divider(height: 1, color: c.border),
            row,
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    required this.required,
  });

  final IconData icon;
  final String label;
  final String value;
  final String required;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(value, style: t.titleM)),
          SizedBox(
            width: 90,
            child: Column(
              children: <Widget>[
                Icon(icon, color: c.gold, size: 18),
                Text(label.toUpperCase(), style: t.caption),
              ],
            ),
          ),
          Expanded(
            child: Text(required, style: t.titleM, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}
