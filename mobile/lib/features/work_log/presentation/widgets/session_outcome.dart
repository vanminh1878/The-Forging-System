import 'package:flutter/material.dart';

import '../../../../core/design/color_utils.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../schedule/domain/schedule_models.dart' show SessionStatus;
import '../../../schedule/presentation/widgets/session_status_style.dart';
import '../../domain/work_log.dart';

/// How much of the session was completed, as a bar coloured by the verdict.
class CompletionBar extends StatelessWidget {
  const CompletionBar({super.key, required this.percent, required this.status});

  final int percent;
  final SessionStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final color = sessionStatusColor(c, status);
    return Semantics(
      label: 'Mức hoàn thành $percent phần trăm',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text('Mức hoàn thành', style: t.caption)),
              Text('$percent%', style: t.titleS.copyWith(color: color)),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: (percent / 100).clamp(0, 1).toDouble(),
            minHeight: 8,
            color: color,
            backgroundColor: c.borderStrong,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }
}

/// What the coach wrote about the learner.
class CoachNoteBox extends StatelessWidget {
  const CoachNoteBox({super.key, required this.note, this.maxLines});

  final String note;

  /// Null shows the whole note.
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.gold.fade(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.gold.fade(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconLabel(
              icon: HvpIcons.note, label: 'Ghi chú của Coach', style: t.label),
          const SizedBox(height: 4),
          Text(note,
              style: t.body,
              maxLines: maxLines,
              overflow: maxLines == null ? null : TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

/// Completion, attitude points and coach note of one entry; empty when the
/// coach has recorded none of them.
class SessionOutcome extends StatelessWidget {
  const SessionOutcome({super.key, required this.entry, this.noteLines});

  final WorkLogEntry entry;
  final int? noteLines;

  @override
  Widget build(BuildContext context) {
    final percent = entry.completionPercent;
    final reason = entry.attitudeReason;
    final note = entry.coachNote;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (percent != null) ...<Widget>[
          const SizedBox(height: 10),
          CompletionBar(percent: percent, status: entry.status),
        ],
        if (reason != null) ...<Widget>[
          const SizedBox(height: 8),
          StatusChip(
              label: 'Điểm thái độ: $reason',
              tone: ChipTone.gold,
              icon: HvpIcons.lightning),
        ],
        if (note != null) ...<Widget>[
          const SizedBox(height: 8),
          CoachNoteBox(note: note, maxLines: noteLines),
        ],
      ],
    );
  }
}
