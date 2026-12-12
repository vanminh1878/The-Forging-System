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
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // Full width, so the pool of light is as wide as it can be.
                _LitName(name: trial.memberName),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: <Widget>[
                      RankBadge(
                        rankOrder: trial.targetRankOrder,
                        size: 150,
                      ),
                      const SizedBox(height: 16),
                      const IconLabel(
                        icon: HvpIcons.celebration,
                        label: 'CHÚC MỪNG',
                      ),
                      const _Title(),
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
                        label: 'Đã nâng lên hạng $numeral và '
                            'gửi thông báo cho học viên.',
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
              ],
            ),
          ),
        ),
        if (hvpEntranceEnabled) const Positioned.fill(child: Fireworks()),
      ],
    );
  }
}

/// The learner's name standing in the pool of light of the ceiling lamps.
class _LitName extends StatelessWidget {
  const _LitName({required this.name});

  final String name;

  /// Taller than the lamps are drawn, so the pool can hold two lines.
  static const double _height = 200;

  /// Share of the pool the name may take; a box this size stays inside the oval.
  static const double _widthShare = 0.76;
  static const double _heightShare = 0.62;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return LayoutBuilder(
      builder: (context, constraints) {
        final sx = constraints.maxWidth / HvpSpotlight.designWidth;
        const sy = _height / HvpSpotlight.designHeight;
        const pool = HvpSpotlight.pool;
        return SizedBox(
          height: _height,
          width: constraints.maxWidth,
          child: Stack(
            children: <Widget>[
              const Positioned.fill(child: HvpSpotlight()),
              Positioned.fromRect(
                rect: Rect.fromCenter(
                  center: Offset(pool.center.dx * sx, pool.center.dy * sy),
                  width: pool.width * sx * _widthShare,
                  height: pool.height * sy * _heightShare,
                ),
                // A name too long for the light shrinks; it is never cut.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _twoLines(name.toUpperCase()),
                    textAlign: TextAlign.center,
                    // Room for the stacked Vietnamese accents.
                    style: t.displayM.copyWith(height: 1.15),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Breaks a long name between words, keeping both lines as even as possible.
  static String _twoLines(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    if (name.length <= 14 || words.length < 2) return name;
    var best = name;
    var longest = name.length;
    for (var cut = 1; cut < words.length; cut++) {
      final first = words.sublist(0, cut).join(' ');
      final second = words.sublist(cut).join(' ');
      final length =
          first.length > second.length ? first.length : second.length;
      if (length < longest) {
        longest = length;
        best = '$first\n$second';
      }
    }
    return best;
  }
}

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        children: <Widget>[
          Icon(HvpIcons.trendingUp, color: c.gold, size: 44),
          const SizedBox(width: 8),
          Text('THĂNG CẤP', style: t.displayL.copyWith(color: c.gold)),
        ],
      ),
    );
  }
}
