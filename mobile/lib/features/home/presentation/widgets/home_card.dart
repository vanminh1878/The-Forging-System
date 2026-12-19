import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';

class HomeCard extends StatelessWidget {
  const HomeCard(
      {super.key, required this.child, this.onTap, this.highlighted = false});

  final Widget child;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = context.hvp;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: highlighted ? colors.gold : colors.border),
    );
    return Material(
      color: highlighted ? colors.surfaceHigh : colors.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}
