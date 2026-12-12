import 'package:flutter/material.dart';

import '../../../../core/design/color_utils.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/rank_palette.dart';
import '../../domain/rank_trial.dart';
import 'rank_trial_versus.dart';

/// Head of the detail screen: the ring split between the colour of the rank
/// held now and the colour of the rank being tried for.
class RankTrialArena extends StatelessWidget {
  const RankTrialArena({super.key, required this.trial, this.currentName});

  final RankTrial trial;
  final String? currentName;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return CustomPaint(
      painter: _ArenaPainter(
        left: RankPalette.of(trial.currentRankOrder).mid,
        right: RankPalette.of(trial.targetRankOrder).mid,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
        child: Column(
          children: <Widget>[
            RankTrialVersus(
              trial: trial,
              currentName: currentName,
              badgeSize: 76,
            ),
            const SizedBox(height: 8),
            Text(
              trial.memberName.toUpperCase(),
              style: t.displayM,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ArenaPainter extends CustomPainter {
  const _ArenaPainter({required this.left, required this.right});

  final Color left;
  final Color right;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(w * 0.56, 0)
        ..lineTo(w * 0.42, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = left.fade(0.26),
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.58, 0)
        ..lineTo(w, 0)
        ..lineTo(w, h)
        ..lineTo(w * 0.44, h)
        ..close(),
      Paint()..color = right.fade(0.26),
    );
  }

  @override
  bool shouldRepaint(covariant _ArenaPainter old) =>
      old.left != left || old.right != right;
}
