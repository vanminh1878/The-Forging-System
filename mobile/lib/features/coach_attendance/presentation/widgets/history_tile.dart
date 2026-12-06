import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_avatar.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../schedule/presentation/widgets/session_status_style.dart';
import '../../domain/history.dart';

/// One review I recorded.
class CoachHistoryTile extends StatelessWidget {
  const CoachHistoryTile({super.key, required this.entry, this.onTap});

  final HistoryEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final percent = entry.completionPercent;
    final reason = entry.attitudeReason;
    final note = entry.coachNote;
    final result = <String>[
      if (percent != null) 'Hoàn thành $percent%',
      if (entry.dpAwarded > 0) '+${formatInt(entry.dpAwarded)} DP',
      if (entry.marksAwarded > 0) '+${formatInt(entry.marksAwarded)} Marks',
    ].join(' · ');
    return HvpCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              HvpAvatar(url: entry.avatarUrl, name: entry.memberName, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Text(entry.memberName,
                    style: t.bodyL,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              SessionStatusChip(status: entry.status),
            ],
          ),
          const SizedBox(height: 8),
          IconLabel(
            icon: HvpIcons.glove,
            label:
                '${entry.sessionTitle ?? 'Buổi tập'} · ${formatDateTime(entry.startsAt)}',
            maxLines: 2,
          ),
          if (result.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            IconLabel(
                icon: HvpIcons.checks, iconColor: c.emerald, label: result),
          ],
          if (reason != null) ...<Widget>[
            const SizedBox(height: 6),
            StatusChip(
                label: 'Thái độ: $reason',
                tone: ChipTone.gold,
                icon: HvpIcons.lightning),
          ],
          if (note != null) ...<Widget>[
            const SizedBox(height: 4),
            IconLabel(icon: HvpIcons.note, label: note, maxLines: 2),
          ],
          const SizedBox(height: 4),
          Text('Chấm lúc ${formatDateTime(entry.confirmedAt)}',
              style: t.caption),
        ],
      ),
    );
  }
}
