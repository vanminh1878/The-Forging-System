import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../schedule/domain/schedule_dates.dart';
import '../../domain/coach_session.dart';
import 'progress_ring.dart';

/// Headline of a day: sessions, learners and what still waits for a review.
class DaySummaryCard extends StatelessWidget {
  const DaySummaryCard({super.key, required this.day, required this.summary});

  final DateTime day;
  final CoachDaySummary summary;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final headline = summary.learners == 0
        ? 'Chưa có học viên cần đánh giá'
        : summary.pending == 0
            ? 'Bạn đã đánh giá xong tất cả học viên'
            : 'Còn ${summary.pending} học viên chờ đánh giá';
    return HvpCard(
      highlighted: true,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                IconLabel(
                    icon: HvpIcons.event,
                    label:
                        '${weekdayLong(day.weekday)} · ${formatDayMonth(day)}',
                    style: t.label),
                const SizedBox(height: 6),
                Text(headline, style: t.titleM),
                const SizedBox(height: 6),
                Text('${summary.sessions} buổi · ${summary.learners} học viên',
                    style: t.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ProgressRing(
            size: 76,
            value: summary.progress,
            label: '${(summary.progress * 100).floor()}%',
            semanticLabel:
                'Đã đánh giá ${summary.reviewed} trên ${summary.learners} học viên',
          ),
        ],
      ),
    );
  }
}
