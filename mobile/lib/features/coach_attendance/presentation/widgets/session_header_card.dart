import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../schedule/domain/schedule_dates.dart';
import '../../domain/coach_session.dart';
import '../../domain/roster_member.dart';
import 'progress_ring.dart';

/// Top of the session screen. The counts come from the roster itself, so they
/// follow every review; [session] is null when it could not be loaded.
class SessionHeaderCard extends StatelessWidget {
  const SessionHeaderCard(
      {super.key, required this.session, required this.members});

  final CoachSession? session;
  final List<RosterMember> members;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final s = session;
    final reviewed = members.where((m) => m.isReviewed).length;
    final checkedIn = members.where((m) => m.hasCheckedIn).length;
    final lesson = s?.lessonPlanTitle;
    return HvpCard(
      highlighted: true,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (s != null) ...<Widget>[
                  Text(s.displayTitle,
                      style: t.titleL,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 6),
                  IconLabel(
                      icon: HvpIcons.clock,
                      label:
                          '${formatSessionDay(s.date)} · ${formatTimeRange(s.startsAt, s.endsAt)}'),
                  const SizedBox(height: 4),
                  IconLabel(icon: HvpIcons.mapPin, label: s.branchName),
                  if (lesson != null) ...<Widget>[
                    const SizedBox(height: 4),
                    IconLabel(
                        icon: HvpIcons.lesson, label: lesson, maxLines: 2),
                  ],
                  const SizedBox(height: 8),
                ],
                Text('${members.length} đăng ký · $checkedIn đã check-in',
                    style: t.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ProgressRing(
            size: 76,
            value: members.isEmpty ? 0 : reviewed / members.length,
            label: '$reviewed/${members.length}',
            semanticLabel:
                'Đã đánh giá $reviewed trên ${members.length} học viên',
          ),
        ],
      ),
    );
  }
}
