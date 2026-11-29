import 'package:flutter/material.dart';

import '../design/brand_palette.dart';
import '../design/chamfer_border.dart';
import '../design/color_utils.dart';
import '../design/hvp_context.dart';
import '../design/hvp_layout.dart';
import 'hvp_logo.dart';

/// The logo as on the app icon: black on a cream plate inside a chamfered yellow frame.
class BrandTile extends StatelessWidget {
  const BrandTile({super.key, required this.size, this.glow = false});

  final double size;
  final bool glow;

  static const double _cut = 0.22;
  static const double _frame = 0.08;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'HVP Boxing',
      image: true,
      child: ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(size * _frame),
          decoration: ShapeDecoration(
            shape: ChamferBorder(cut: size * _cut),
            gradient: BrandPalette.gradient,
            shadows: glow
                ? <BoxShadow>[
                    BoxShadow(
                        color: BrandPalette.yellow.fade(0.45),
                        blurRadius: size * 0.2)
                  ]
                : null,
          ),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: ChamferBorder(cut: size * (1 - 2 * _frame) * _cut),
              color: BrandPalette.plate,
            ),
            child: Center(
              child: Image.asset(
                HvpLogo.asset,
                width: size * 0.66,
                height: size * 0.66,
                fit: BoxFit.contain,
                color: BrandPalette.logoInk,
                colorBlendMode: BlendMode.srcIn,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A logo tile inside two soft rings, the centrepiece of the full-page invitations.
class BrandHalo extends StatelessWidget {
  const BrandHalo(
      {super.key, required this.tile, this.badge, this.glow = false});

  /// Edge of the logo tile; the rings are about half as large again.
  final double tile;
  final IconData? badge;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final p = BrandPalette.of(context);
    final outer = tile * 1.5;
    Widget ring(double size, {Color? fill, Color? line}) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: fill,
            border: line == null ? null : Border.all(color: line),
          ),
        );
    return SizedBox(
      width: outer,
      height: outer,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          ring(outer, line: p.outline),
          ring(outer * 0.84, fill: p.tint),
          BrandTile(size: tile, glow: glow),
          if (badge != null)
            Positioned(
              right: outer * 0.1,
              bottom: outer * 0.1,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: BrandPalette.yellow,
                  border: Border.all(color: p.surface, width: 4),
                ),
                child: Icon(badge, size: 22, color: BrandPalette.logoInk),
              ),
            ),
        ],
      ),
    );
  }
}

/// The yellow call to action of the brand moments.
class BrandButton extends StatelessWidget {
  const BrandButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    const shape = ChamferBorder(cut: 13);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: const ShapeDecoration(
              shape: shape, gradient: BrandPalette.gradient),
          child: InkWell(
            customBorder: shape,
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                  minHeight: HvpLayout.minTap + 4, minWidth: double.infinity),
              child: Center(
                heightFactor: 1,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Text(
                    label.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: context.txt.titleM.copyWith(
                        color: BrandPalette.logoInk, letterSpacing: 1.4),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
