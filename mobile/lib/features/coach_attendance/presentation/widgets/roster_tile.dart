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
import '../../domain/academy.dart';
import '../../domain/roster_member.dart';
import '../../../../core/widgets/hvp_button.dart';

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

/// Where a learner stands on the Academy / exam result of the session.
class AcademyResultChip extends StatelessWidget {
  const AcademyResultChip({super.key, required this.member});

  final RosterMember member;

  @override
  Widget build(BuildContext context) => switch (member.academyResult) {
        AcademyResult.pass => const StatusChip(
            label: 'Kiểm tra: Đạt',
            tone: ChipTone.success,
            icon: HvpIcons.trophy),
        AcademyResult.fail => const StatusChip(
            label: 'Kiểm tra: Không đạt',
            tone: ChipTone.danger,
            icon: HvpIcons.xCircle),
        null => member.status == SessionStatus.confirmedPass
            ? const StatusChip(
                label: 'Chờ kết quả kiểm tra',
                tone: ChipTone.warning,
                icon: HvpIcons.hourglass)
            : const SizedBox.shrink(),
      };
}

/// One learner of a session: who, when they arrived and what was recorded.
class RosterTile extends StatelessWidget {
  const RosterTile({
    super.key,
    required this.member,
    this.onTap,
    this.leading,
    this.showAcademy = false,
    this.onAcademy,
  });

  final RosterMember member;
  final VoidCallback? onTap;

  /// Shown before the avatar (the check box of the multi selection).
  final Widget? leading;

  /// The session takes an Academy / exam result: show where the learner stands.
  final bool showAcademy;

  /// Opens the result form; null when no result can be recorded now.
  final VoidCallback? onAcademy;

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
              if (showAcademy) AcademyResultChip(member: member),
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
          if (showAcademy && onAcademy != null) ...<Widget>[
            const SizedBox(height: 8),
            HvpButton.secondary(
              label: member.academyResult == AcademyResult.fail
                  ? 'Sửa kết quả kiểm tra'
                  : 'Ghi kết quả kiểm tra',
              icon: HvpIcons.trophy,
              small: true,
              onPressed: onAcademy,
            ),
          ],
        ],
      ),
    );
  }
}
