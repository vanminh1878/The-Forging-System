import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../schedule/domain/schedule_dates.dart';
import '../../../schedule/presentation/widgets/session_status_style.dart';
import '../../domain/work_log.dart';
import 'session_outcome.dart';

/// One trained (or missed) session of the work log.
class WorkLogCard extends StatelessWidget {
  const WorkLogCard({super.key, required this.entry, this.onTap});

  final WorkLogEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final coach = entry.coachName;
    final lesson = entry.lessonPlanTitle;
    final points = <String>[
      if (entry.dpAwarded > 0) '+${formatInt(entry.dpAwarded)} DP',
      if (entry.marksAwarded > 0) '+${formatInt(entry.marksAwarded)} Marks',
    ].join(' · ');
    return HvpCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconLabel(
            icon: HvpIcons.event,
            label:
                '${formatSessionDay(entry.date)} · ${formatTimeRange(entry.startsAt, entry.endsAt)}',
            style: t.label,
          ),
          const SizedBox(height: 6),
          Text(entry.displayTitle,
              style: t.titleM, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          IconLabel(
            icon: HvpIcons.mapPin,
            label: <String>[entry.branchName, if (coach != null) coach]
                .join(' · '),
            maxLines: 2,
          ),
          if (lesson != null) ...<Widget>[
            const SizedBox(height: 4),
            IconLabel(icon: HvpIcons.lesson, label: lesson, maxLines: 2),
          ],
          const SizedBox(height: 8),
          // Completion status, then what the coach recorded.
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SessionStatusChip(status: entry.status),
              if (entry.isExam)
                const StatusChip(
                    label: 'Kiểm tra',
                    tone: ChipTone.warning,
                    icon: HvpIcons.exam),
              if (points.isNotEmpty)
                IconLabel(
                    icon: HvpIcons.coins, iconColor: c.emerald, label: points),
            ],
          ),
          SessionOutcome(entry: entry, noteLines: 3),
        ],
      ),
    );
  }
}
