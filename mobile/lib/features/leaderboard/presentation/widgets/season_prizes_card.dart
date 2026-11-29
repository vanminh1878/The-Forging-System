import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../domain/leaderboard_rules.dart';
import '../../domain/season_results.dart';

/// The prize of each place group of one season.
class SeasonPrizesCard extends StatelessWidget {
  const SeasonPrizesCard({super.key, required this.season});

  final SeasonSummary season;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return HvpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconLabel(
            icon: HvpIcons.gift,
            label: 'PHẦN THƯỞNG MÙA ${season.year}',
            style: t.titleS,
          ),
          const SizedBox(height: 8),
          if (season.prizes.isEmpty)
            Text('Phần thưởng sẽ được thông báo sau.', style: t.bodySmall)
          else
            for (final (label, prize) in prizeGroups(season.prizes))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(width: 92, child: Text(label, style: t.caption)),
                    Expanded(
                      child: Text(prize ?? 'Chưa công bố', style: t.body),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
