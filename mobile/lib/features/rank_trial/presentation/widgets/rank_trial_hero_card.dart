import 'package:flutter/material.dart';

import '../../../../core/design/color_utils.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../domain/rank_trial.dart';
import 'rank_trial_versus.dart';

/// Poster of the learner who has waited longest, at the top of the queue.
class RankTrialHeroCard extends StatelessWidget {
  const RankTrialHeroCard({
    super.key,
    required this.trial,
    required this.number,
    required this.waitingDays,
    required this.canDecide,
    required this.onTap,
    this.requirement,
    this.currentName,
  });

  final RankTrial trial;

  /// Position in the queue, 1 is first.
  final int number;
  final int? waitingDays;
  final bool canDecide;
  final VoidCallback onTap;

  /// Ladder entry of the target rank; null while unknown.
  final RankTrialRank? requirement;
  final String? currentName;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final honorary = trial.approverRole == RankTrialApprover.admin;
    final (IconData actionIcon, String action) = !canDecide
        ? (HvpIcons.eye, 'Xem chi tiết')
        : honorary
            ? (HvpIcons.verified, 'Xét duyệt')
            : (HvpIcons.grading, 'Chấm điểm');
    return HvpCard(
      onTap: onTap,
      cut: 20,
      padding: EdgeInsets.zero,
      highlighted: honorary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Strip(
            honorary: honorary,
            icon: honorary ? HvpIcons.crown : HvpIcons.userFill,
            title: honorary
                ? 'Ứng viên ${trial.targetRankName}'
                : 'Thí sinh ${number.toString().padLeft(2, '0')}',
            waitingDays: waitingDays,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
            child: RankTrialVersus(trial: trial, currentName: currentName),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Text(
              trial.memberName.toUpperCase(),
              style: t.displayS,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (trial.dp != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              child:
                  _DpMeter(dp: trial.dp!, threshold: requirement?.dpThreshold),
            ),
          const SizedBox(height: 10),
          Divider(height: 1, color: c.borderStrong),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(actionIcon, color: c.gold, size: 22),
                const SizedBox(width: 8),
                Text(
                  action.toUpperCase(),
                  style: t.titleM.copyWith(color: c.gold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({
    required this.honorary,
    required this.icon,
    required this.title,
    required this.waitingDays,
  });

  final bool honorary;
  final IconData icon;
  final String title;
  final int? waitingDays;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final style = context.txt.titleS.copyWith(color: c.onGold);
    final content = Padding(
      // Clear of the cut corner on the left.
      padding: const EdgeInsets.fromLTRB(24, 7, 12, 7),
      // Too long for one line, the waiting time moves below the title.
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 2,
          children: <Widget>[
            IconLabel(
              icon: icon,
              iconColor: c.onGold,
              label: title.toUpperCase(),
              style: style,
            ),
            if (waitingDays != null)
              IconLabel(
                icon: HvpIcons.hourglass,
                iconColor: c.onGold,
                label: 'CHỜ $waitingDays NGÀY',
                style: style,
              ),
          ],
        ),
      ),
    );
    if (honorary) {
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[c.goldDeep, c.goldBright, c.goldDeep],
          ),
        ),
        child: content,
      );
    }
    return CustomPaint(
      painter: _StripePainter(c.gold, c.goldBright),
      child: content,
    );
  }
}

/// Slanted two-tone stripes, the hand-wrap tape of the ring corner.
class _StripePainter extends CustomPainter {
  const _StripePainter(this.base, this.stripe);

  final Color base;
  final Color stripe;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    final paint = Paint()..color = stripe.fade(0.7);
    final skew = size.height * 0.5;
    for (double x = 0; x < size.width + skew; x += 28) {
      canvas.drawPath(
        Path()
          ..moveTo(x, size.height)
          ..relativeLineTo(9, 0)
          ..relativeLineTo(skew, -size.height)
          ..relativeLineTo(-9, 0)
          ..close(),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StripePainter old) =>
      old.base != base || old.stripe != stripe;
}

/// DP at the time of the request against what the target rank asks for.
class _DpMeter extends StatelessWidget {
  const _DpMeter({required this.dp, required this.threshold});

  final int dp;
  final int? threshold;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final need = threshold;
    final reached = need == null || dp >= need;
    return Column(
      children: <Widget>[
        if (need != null && need > 0) ...<Widget>[
          Container(
            height: 7,
            color: c.border,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: (dp / need).clamp(0, 1).toDouble(),
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[c.goldDeep, c.gold, c.red],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 4,
          children: <Widget>[
            IconLabel(
              icon: HvpIcons.lightning,
              label: '${formatInt(dp)} DP lúc gửi',
            ),
            if (need != null)
              IconLabel(
                icon: reached ? HvpIcons.checkCircle : HvpIcons.warning,
                iconColor: reached ? c.emerald : c.amber,
                label: '${reached ? 'Đạt' : 'Chưa đạt'} mốc ${formatInt(need)}',
              ),
          ],
        ),
      ],
    );
  }
}
