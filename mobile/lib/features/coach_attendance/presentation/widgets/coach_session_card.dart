import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../schedule/domain/schedule_dates.dart';
import '../../domain/coach_session.dart';
import 'progress_ring.dart';

/// One of my sessions: when, where, what, and how far the review is.
class CoachSessionCard extends StatelessWidget {
  const CoachSessionCard({super.key, required this.session, this.onTap});

  final CoachSession session;
  final VoidCallback? onTap;

  /// The line under the card: what is left to do.
  static String actionLine(CoachSession s) {
    if (s.isCancelled) return 'Buổi tập đã bị huỷ';
    if (s.registered == 0) return 'Chưa có học viên đăng ký';
    if (s.isDone) return 'Đã đánh giá xong ${s.registered} học viên';
    return 'Còn ${s.pending} học viên chưa đánh giá · ${s.checkedIn} đã check-in';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final lesson = session.lessonPlanTitle;
    return HvpCard(
      onTap: onTap,
      accent: session.isCancelled ? c.textMuted : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    IconLabel(
                        icon: HvpIcons.clock,
                        label:
                            formatTimeRange(session.startsAt, session.endsAt),
                        style: t.label),
                    const SizedBox(height: 4),
                    Text(session.displayTitle,
                        style: t.titleM,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    IconLabel(
                        icon: HvpIcons.mapPin,
                        label: session.branchName,
                        maxLines: 1),
                    if (lesson != null) ...<Widget>[
                      const SizedBox(height: 4),
                      IconLabel(
                          icon: HvpIcons.lesson, label: lesson, maxLines: 2),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        StatusChip(
                            label: session.sessionType.label,
                            tone: ChipTone.gold,
                            icon: HvpIcons.book),
                        if (session.isExam)
                          const StatusChip(
                              label: 'Kiểm tra',
                              tone: ChipTone.warning,
                              icon: HvpIcons.exam),
                        if (session.isCancelled)
                          const StatusChip(
                              label: 'Đã huỷ', icon: HvpIcons.block),
                      ],
                    ),
                  ],
                ),
              ),
              if (!session.isCancelled) ...<Widget>[
                const SizedBox(width: 12),
                ProgressRing(
                  value: session.progress,
                  label: '${session.reviewed}/${session.registered}',
                  semanticLabel:
                      'Đã đánh giá ${session.reviewed} trên ${session.registered} học viên',
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          IconLabel(
            icon: session.isDone ? HvpIcons.checkCircle : HvpIcons.users,
            iconColor: session.isDone ? c.emerald : null,
            label: actionLine(session),
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }
}
