import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/rank_badge.dart';
import '../../domain/rank_trial.dart';

/// The two corners of a trial: the rank held now and the rank being tried for.
class RankTrialVersus extends StatelessWidget {
  const RankTrialVersus({
    super.key,
    required this.trial,
    this.currentName,
    this.badgeSize = 64,
  });

  final RankTrial trial;

  /// Name of the rank held now, when the request did not record it.
  final String? currentName;

  /// Size of the current badge; the target one is a quarter bigger.
  final double badgeSize;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: _Corner(
            order: trial.currentRankOrder,
            size: badgeSize,
            caption: 'Hạng hiện tại',
            name: trial.currentRankName ?? currentName ?? '',
          ),
        ),
        Column(
          children: <Widget>[
            Icon(HvpIcons.rankUp, color: c.gold, size: 40),
            // Tight letters leave the corners room on a narrow phone.
            Text(
              'THĂNG CẤP',
              style: t.labelStrong.copyWith(letterSpacing: 0.4),
            ),
          ],
        ),
        Expanded(
          child: _Corner(
            order: trial.targetRankOrder,
            size: badgeSize * 1.25,
            caption: 'Hạng thi lên',
            name: trial.targetRankName,
          ),
        ),
      ],
    );
  }
}

class _Corner extends StatelessWidget {
  const _Corner({
    required this.order,
    required this.size,
    required this.caption,
    required this.name,
  });

  final int order;
  final double size;
  final String caption;
  final String name;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return Column(
      children: <Widget>[
        RankBadge(rankOrder: order, size: size),
        const SizedBox(height: 8),
        Text(caption, style: t.caption, textAlign: TextAlign.center),
        Text(
          name.toUpperCase(),
          style: t.titleS.copyWith(letterSpacing: 0),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
