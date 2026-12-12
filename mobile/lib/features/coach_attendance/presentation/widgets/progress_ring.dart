import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';

/// Ring showing how much of a roster is reviewed, with a short label inside.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.label,
    required this.semanticLabel,
    this.size = 68,
    this.icon,
  });

  /// 0..1.
  final double value;
  final String label;
  final String semanticLabel;
  final double size;

  /// Shown above the label.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            CircularProgressIndicator(
              value: value,
              strokeWidth: 6,
              strokeCap: StrokeCap.round,
              color: value >= 1 ? c.emerald : c.gold,
              backgroundColor: c.borderStrong,
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (icon != null) Icon(icon, size: 20, color: c.gold),
                      Text(label, style: context.txt.titleM),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
