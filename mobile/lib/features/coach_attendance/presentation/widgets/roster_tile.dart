import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_avatar.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../schedule/domain/schedule_models.dart' show SessionStatus;
import '../../../schedule/presentation/widgets/session_status_style.dart';
import '../../domain/roster_member.dart';

/// The status as the coach reads it: what the learner still waits for.
class RosterStatusChip extends StatelessWidget {
  const RosterStatusChip({super.key, required this.status});

  final SessionStatus status;

  @override
  Widget build(BuildContext context) => switch (status) {
        SessionStatus.upcoming =>
          const StatusChip(label: 'Chưa check-in', icon: HvpIcons.clock),
        SessionStatus.awaitingCoach => const StatusChip(
            label: 'Chờ đánh giá',
            tone: ChipTone.warning,
            icon: HvpIcons.hourglass),
        _ => SessionStatusChip(status: status),
      };
}

/// One learner of a session: who, when they arrived and what was recorded.
class RosterTile extends StatelessWidget {
  const RosterTile({super.key, required this.member, this.onTap, this.leading});

  final RosterMember member;
  final VoidCallback? onTap;

  /// Shown before the avatar (the check box of the multi selection).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final rank = member.rankName;
    final checkin = member.checkinAt;
    final percent = member.completionPercent;
    final note = member.coachNote;
    final result = <String>[
      if (percent != null) 'Hoàn thành $percent%',
      if (member.dpAwarded > 0) '+${formatInt(member.dpAwarded)} DP',
    ].join(' · ');
    return HvpCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (leading != null) ...<Widget>[
                leading!,
                const SizedBox(width: 8),
              ],
              HvpAvatar(url: member.avatarUrl, name: member.fullName, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(member.fullName,
                        style: t.bodyL,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    Text(
                      <String>[member.memberCode, if (rank != null) rank]
                          .join(' · '),
                      style: t.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              RosterStatusChip(status: member.status),
              if (member.otherBranch)
                const StatusChip(
                    label: 'Khác chi nhánh',
                    tone: ChipTone.info,
                    icon: HvpIcons.mapPin),
              if (checkin != null)
                IconLabel(
                    icon: HvpIcons.login,
                    label: 'Check-in ${formatTime(checkin)}'),
            ],
          ),
          if (result.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            IconLabel(
                icon: HvpIcons.checks, iconColor: c.emerald, label: result),
          ],
          if (note != null) ...<Widget>[
            const SizedBox(height: 6),
            IconLabel(icon: HvpIcons.note, label: note, maxLines: 2),
          ],
        ],
      ),
    );
  }
}

/// One line of an Academy / exam session: who, and the one thing that matters on
/// the attendance tab. Results have their own tab.
class CompactRosterTile extends StatelessWidget {
  const CompactRosterTile(
      {super.key, required this.member, this.onTap, this.leading});

  final RosterMember member;
  final VoidCallback? onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final checkin = member.checkinAt;
    final percent = member.completionPercent;
    final status = member.status;
    final sub = <String>[
      checkin != null ? 'Check-in ${formatTime(checkin)}' : member.memberCode,
      if (member.otherBranch) 'Khác chi nhánh',
    ].join(' · ');
    return HvpCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[leading!, const SizedBox(width: 8)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(member.fullName,
                    style: t.bodyL,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                IconLabel(
                    icon: checkin != null ? HvpIcons.login : HvpIcons.user,
                    label: sub),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (percent != null && status == SessionStatus.confirmedPass)
            StatusChip(
                label: 'Đạt $percent%',
                tone: ChipTone.success,
                icon: HvpIcons.checkCircle)
          else if (percent != null && status == SessionStatus.confirmedFail)
            StatusChip(
                label: 'Không đạt $percent%',
                tone: ChipTone.danger,
                icon: HvpIcons.xCircle)
          else
            RosterStatusChip(status: status),
        ],
      ),
    );
  }
}
