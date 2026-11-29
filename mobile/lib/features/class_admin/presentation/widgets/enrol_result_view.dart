import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_avatar.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../reception_checkin/domain/member_hit.dart';
import '../../domain/class_models.dart';

/// What one batch enrolment did: the class as it was before, who was picked, and the server's answer.
class EnrolReport {
  const EnrolReport(
      {required this.summary, required this.picked, required this.result});

  final ClassSummary summary;
  final Map<String, MemberHit> picked;
  final BulkEnrolResult result;
}

/// CLS-08: shown when not everyone could be added - how many made it, the seats now, and why the others did not.
class EnrolResultView extends StatelessWidget {
  const EnrolResultView(
      {super.key,
      required this.report,
      required this.onDone,
      required this.onAddMore});

  final EnrolReport report;
  final VoidCallback onDone;
  final VoidCallback onAddMore;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final added = report.result.addedIds;
    final failed = report.result.failed;
    final total = added.length + failed.length;
    final summary = report.summary;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      children: <Widget>[
        Center(child: _Ring(done: added.length, total: total)),
        const SizedBox(height: 8),
        Text(
          added.isEmpty
              ? 'CHƯA THÊM ĐƯỢC AI'
              : 'THÊM ${added.length} HỌC VIÊN THÀNH CÔNG',
          textAlign: TextAlign.center,
          style: t.titleL,
        ),
        const SizedBox(height: 4),
        Text('${summary.name} · còn ${failed.length} người cần xử lý',
            textAlign: TextAlign.center, style: t.bodySmall),
        const SizedBox(height: 12),
        _Seats(
            before: summary.enrolledCount,
            added: added.length,
            capacity: summary.capacity),
        for (final id in added)
          _Row(
            name: report.picked[id]?.fullName ?? 'Học viên',
            detail: report.picked[id]?.memberCode ?? '',
          ),
        for (final f in failed)
          _Row(
            name: report.picked[f.memberId]?.fullName ?? 'Học viên',
            detail: report.picked[f.memberId]?.memberCode ?? '',
            problem: f.message,
          ),
        const SizedBox(height: 16),
        HvpButton.primary(label: 'Xong', expand: true, onPressed: onDone),
        const SizedBox(height: 4),
        TextButton(
          onPressed: onAddMore,
          child:
              Text('Thêm học viên khác', style: t.body.copyWith(color: c.gold)),
        ),
      ],
    );
  }
}

/// "2/3" inside a ring filled by the share that was added.
class _Ring extends StatelessWidget {
  const _Ring({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return Semantics(
      label: 'Đã thêm $done trên $total',
      excludeSemantics: true,
      child: CustomPaint(
        painter: _RingPainter(
          share: total == 0 ? 0 : done / total,
          track: c.redSoft,
          fill: c.emerald,
          accent: c.gold,
        ),
        child: SizedBox(
          width: 140,
          height: 124,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text('$done/$total', style: t.titleL.copyWith(fontSize: 36)),
              Text('đã thêm', style: t.caption),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(
      {required this.share,
      required this.track,
      required this.fill,
      required this.accent});

  final double share;
  final Color track;
  final Color fill;
  final Color accent;

  /// Confetti dots around the ring, as fractions of the area.
  static const List<Offset> _dots = <Offset>[
    Offset(0.08, 0.22),
    Offset(0.90, 0.14),
    Offset(0.95, 0.74),
    Offset(0.07, 0.78),
    Offset(0.78, 0.03),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final ring = Rect.fromCircle(center: center, radius: 50);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(ring, 0, math.pi * 2, false, stroke..color = track);
    if (share > 0) {
      canvas.drawArc(
          ring, -math.pi / 2, math.pi * 2 * share, false, stroke..color = fill);
      for (var i = 0; i < _dots.length; i++) {
        canvas.drawCircle(
          Offset(_dots[i].dx * size.width, _dots[i].dy * size.height),
          i.isEven ? 4 : 3,
          Paint()..color = i.isEven ? accent : fill,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.share != share || old.fill != fill || old.track != track;
}

/// Places taken now, the ones just filled in green. A class without a limit only shows the count.
class _Seats extends StatelessWidget {
  const _Seats(
      {required this.before, required this.added, required this.capacity});

  final int before;
  final int added;
  final int? capacity;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final now = before + added;
    final limit = capacity;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: c.surfaceHigh, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text('Sĩ số lớp', style: t.bodySmall)),
              Text('$now/${limit ?? '∞'} (+$added)', style: t.body),
            ],
          ),
          if (limit != null && limit > 0) ...<Widget>[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 8,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    ColoredBox(color: c.border),
                    _share(now / limit, c.emerald),
                    _share(before / limit, c.gold),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _share(double value, Color color) => FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: value.clamp(0, 1).toDouble(),
        child: ColoredBox(color: color),
      );
}

/// One learner of the batch; [problem] null = added.
class _Row extends StatelessWidget {
  const _Row({required this.name, required this.detail, this.problem});

  final String name;
  final String detail;
  final String? problem;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final reason = problem;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: reason == null ? c.surfaceHigh : c.redSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              HvpAvatar(name: name, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(name,
                        style: t.bodyL,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    Text(detail, style: t.bodySmall),
                  ],
                ),
              ),
              if (reason == null)
                Icon(HvpIcons.checkCircle,
                    color: c.emerald, semanticLabel: 'Đã thêm')
              else
                Text('Chưa thêm', style: t.caption.copyWith(color: c.red)),
            ],
          ),
          if (reason != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(reason, style: t.bodySmall.copyWith(color: c.red)),
          ],
        ],
      ),
    );
  }
}
