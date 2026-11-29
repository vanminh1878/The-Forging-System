import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design/color_utils.dart';
import '../design/hvp_context.dart';

/// Celebration: five fireworks bursting in the upper half of its parent, once, in under three seconds.
/// Starts when it is built (give it a new key to play again), ignores touches, and draws nothing when the
/// phone asks to reduce motion.
class Fireworks extends StatefulWidget {
  const Fireworks({super.key, this.onCompleted});

  final VoidCallback? onCompleted;

  static const int _frames = 160;
  static const Duration duration = Duration(milliseconds: _frames * 1000 ~/ 60);

  @override
  State<Fireworks> createState() => _FireworksState();
}

class _FireworksState extends State<Fireworks>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: Fireworks.duration);
  late final List<_Spark> _sparks = _Spark.show(math.Random());

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onCompleted?.call();
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    final c = context.hvp;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: SizedBox.expand(
          child: CustomPaint(
            painter: _FireworksPainter(
              progress: _controller,
              sparks: _sparks,
              // The light theme uses its deeper tones and thicker trails, or the bursts fade into the paper.
              colors: c.isDark
                  ? <Color>[
                      c.gold,
                      c.goldBright,
                      c.red,
                      c.emerald,
                      c.textPrimary,
                      c.amber,
                      c.info
                    ]
                  : <Color>[
                      c.gold,
                      c.goldBright,
                      c.red,
                      c.emerald,
                      c.info,
                      c.goldDeep
                    ],
              highlight: c.isDark ? c.onRed : c.goldBright,
              strokeWidth: c.isDark ? 2 : 3,
            ),
          ),
        ),
      ),
    );
  }
}

/// One spark of a burst, in the units of a 328 wide design canvas and 60 frames a second.
class _Spark {
  const _Spark({
    required this.center,
    required this.start,
    required this.life,
    required this.velocity,
    required this.color,
    required this.highlighted,
  });

  /// Burst position as a fraction of the area.
  final Offset center;
  final int start;
  final double life;
  final Offset velocity;
  final int color;
  final bool highlighted;

  static const List<(Offset, int)> _bursts = <(Offset, int)>[
    (Offset(0.30, 0.25), 0),
    (Offset(0.72, 0.17), 20),
    (Offset(0.52, 0.33), 40),
    (Offset(0.24, 0.17), 62),
    (Offset(0.76, 0.31), 78),
  ];
  static const int _perBurst = 70;

  static List<_Spark> show(math.Random random) {
    double between(double low, double high) =>
        low + random.nextDouble() * (high - low);
    final sparks = <_Spark>[];
    for (final (center, start) in _bursts) {
      final color = random.nextInt(1000);
      for (var i = 0; i < _perBurst; i++) {
        final angle = i / _perBurst * math.pi * 2 + between(-0.05, 0.05);
        sparks.add(_Spark(
          center: center,
          start: start,
          life: between(45, 75),
          velocity: Offset.fromDirection(angle, between(2.2, 6)),
          color: color,
          highlighted: i % 7 == 0,
        ));
      }
    }
    return sparks;
  }
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter({
    required this.progress,
    required this.sparks,
    required this.colors,
    required this.highlight,
    required this.strokeWidth,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final List<_Spark> sparks;
  final List<Color> colors;
  final Color highlight;
  final double strokeWidth;

  static const double _drag = 0.955;
  static const double _gravity = 0.06;
  static const double _designWidth = 328;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = progress.value * Fireworks._frames;
    final scale = size.width / _designWidth;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;
    for (final spark in sparks) {
      final age = frame - spark.start;
      if (age <= 0 || age >= spark.life) continue;
      final decay = math.pow(_drag, age).toDouble();
      // Distance covered while drag slows the spark down and gravity pulls it.
      final travelled = _drag * (1 - decay) / (1 - _drag);
      final fall = _gravity / (1 - _drag) * (age - travelled);
      final offset = spark.velocity * travelled + Offset(0, fall);
      final velocity = spark.velocity * decay +
          Offset(0, _gravity * (1 - decay) / (1 - _drag));
      final head =
          Offset(spark.center.dx * size.width, spark.center.dy * size.height) +
              offset * scale;
      final base =
          spark.highlighted ? highlight : colors[spark.color % colors.length];
      paint.color = base.fade((spark.life - age) / 40);
      canvas.drawLine(head, head - velocity * 3 * scale, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FireworksPainter old) =>
      old.sparks != sparks || old.highlight != highlight;
}
