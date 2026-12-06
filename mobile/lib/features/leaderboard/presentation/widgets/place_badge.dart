import 'package:flutter/material.dart';

import '../../../../core/design/chamfer_border.dart';
import '../../../../core/design/color_utils.dart';
import '../../../../core/design/hvp_context.dart';

/// The place number of a row. Places 1, 2 and 3 get their own medal colour.
class PlaceBadge extends StatelessWidget {
  const PlaceBadge({super.key, required this.position});

  final int position;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final medal = switch (position) {
      1 => c.gold,
      2 => c.textSecondary,
      3 => c.amber,
      _ => null,
    };
    return Semantics(
      label: 'Hạng $position',
      excludeSemantics: true,
      child: Container(
        width: 44,
        height: 36,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: medal?.fade(0.18),
          shape: ChamferBorder(
            cut: 8,
            side: BorderSide(color: medal?.fade(0.8) ?? c.borderStrong),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '$position',
              style: context.txt.titleM.copyWith(color: medal),
            ),
          ),
        ),
      ),
    );
  }
}
