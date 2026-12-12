import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/design/chamfer_border.dart';
import '../../../../core/design/color_utils.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_avatar.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../schedule/domain/schedule_dates.dart';
import '../../../schedule/domain/schedule_models.dart' show SessionStatus;
import '../../domain/coach_session.dart';
import '../../domain/roster_member.dart';
import 'progress_ring.dart';
import 'roster_tile.dart';

/// The ring look of an Academy / exam session: poster header, ropes, corner
/// colours. Regular sessions keep the plain widgets.

/// Three ring ropes between the header and the list.
class RingRopes extends StatelessWidget {
  const RingRopes({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    return ExcludeSemantics(
      child: Column(
        children: <Widget>[
          for (final color in <Color>[c.red, c.textPrimary, c.gold])
            Container(
              height: 3,
              margin: const EdgeInsets.only(bottom: 3),
              color: color,
            ),
        ],
      ),
    );
  }
}

/// The slanted corner block behind the right side of a poster card.
class _CornerBlockPainter extends CustomPainter {
  const _CornerBlockPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 108.0;
    final left = size.width - width;
    canvas.drawPath(
      Path()
        ..moveTo(left + width * 0.45, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(left, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_CornerBlockPainter old) => old.color != color;
}

/// A card with the slanted block and a bold top edge.
class _PosterCard extends StatelessWidget {
  const _PosterCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    return HvpCard(
      padding: EdgeInsets.zero,
      child: CustomPaint(
        painter: _CornerBlockPainter(c.surfaceHighest),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                  color: c.isDark ? c.gold : c.textPrimary, width: 4),
            ),
          ),
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        ),
      ),
    );
  }
}

/// Fight-card header of the session, with the counts below it.
class ExamHeader extends StatelessWidget {
  const ExamHeader({super.key, required this.session, required this.members});

  final CoachSession session;
  final List<RosterMember> members;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final reviewed = members.where((m) => m.isReviewed).length;
    final checkedIn = members.where((m) => m.hasCheckedIn).length;
    final lesson = session.lessonPlanTitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _PosterCard(
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    CornerTag(
                      label: session.isExam ? 'Buổi kiểm tra' : 'Buổi Academy',
                      icon: HvpIcons.medal,
                      color: c.isDark ? c.gold : c.textPrimary,
                      onColor: c.isDark ? c.onGold : c.surface,
                    ),
                    const SizedBox(height: 8),
                    Text(session.displayTitle.toUpperCase(),
                        style: t.titleL,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 6),
                    IconLabel(
                        icon: HvpIcons.clock,
                        label:
                            '${formatSessionDay(session.date)} · ${formatTimeRange(session.startsAt, session.endsAt)}'),
                    const SizedBox(height: 4),
                    IconLabel(icon: HvpIcons.mapPin, label: session.branchName),
                    if (lesson != null) ...<Widget>[
                      const SizedBox(height: 4),
                      IconLabel(
                          icon: HvpIcons.lesson, label: lesson, maxLines: 2),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ProgressRing(
                size: 80,
                icon: HvpIcons.glove,
                value: members.isEmpty ? 0 : reviewed / members.length,
                label: '$reviewed/${members.length}',
                semanticLabel:
                    'Đã đánh giá $reviewed trên ${members.length} học viên',
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const RingRopes(),
        const SizedBox(height: 7),
        Row(
          children: <Widget>[
            Expanded(
              child: _CountTile(
                  label: 'Đăng ký',
                  value: members.length,
                  icon: HvpIcons.users),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _CountTile(
                  label: 'Check-in', value: checkedIn, icon: HvpIcons.login),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _CountTile(
                  label: 'Đã chấm', value: reviewed, icon: HvpIcons.checks),
            ),
          ],
        ),
      ],
    );
  }
}

/// One count of the header: icon, big numeral, what it counts.
class _CountTile extends StatelessWidget {
  const _CountTile(
      {required this.label, required this.value, required this.icon});

  final String label;
  final int value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return HvpCard(
      cut: 10,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      semanticLabel: '$label: $value',
      child: ExcludeSemantics(
        // The card gives loose width: stretch so the column centres.
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: <Widget>[
              Icon(icon, size: 18, color: c.gold),
              Text('$value', style: t.displayS),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, style: t.bodySmall)),
            ],
          ),
        ),
      ),
    );
  }
}

/// One slanted segment per learner: green, red, a pale colour for a pick that
/// is not saved yet, or empty.
class ResultProgressCard extends StatelessWidget {
  const ResultProgressCard(
      {super.key, required this.saved, required this.picked});

  /// Stored result per learner, in list order; null while there is none.
  final List<bool?> saved;

  /// Unsaved pick per learner, same order.
  final List<bool?> picked;

  /// Beyond this the segments would be slivers, so they are grouped by colour.
  static const int _maxSegments = 24;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final done = saved.where((v) => v != null).length;
    Color colorOf(int i) {
      final stored = saved[i];
      final pick = picked[i];
      if (pick != null) return (pick ? c.emerald : c.red).fade(0.45);
      if (stored != null) return stored ? c.emerald : c.red;
      return c.borderStrong;
    }

    var segments = <Color>[for (var i = 0; i < saved.length; i++) colorOf(i)];
    if (segments.length > _maxSegments) {
      // Keep the proportions: sort the colours and sample evenly.
      final order = <Color, int>{};
      for (final color in segments) {
        order[color] = (order[color] ?? 0) + 1;
      }
      segments = <Color>[
        for (final entry in order.entries)
          for (var i = 0;
              i < (entry.value * _maxSegments / saved.length).ceil();
              i++)
            entry.key,
      ];
    }

    return _PosterCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(HvpIcons.trophy, color: c.gold, size: 22),
              const SizedBox(width: 6),
              Expanded(
                child: Text('ĐÃ CÓ KẾT QUẢ', style: t.titleM),
              ),
              Text('$done/${saved.length}',
                  style: t.displayS.copyWith(color: c.gold)),
            ],
          ),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: Row(
              children: <Widget>[
                for (final color in segments)
                  Expanded(
                    child: Container(
                      height: 9,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      transform: Matrix4.skewX(-0.32),
                      color: color,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const IconLabel(
              icon: HvpIcons.lock, label: 'Đạt rồi thì không sửa được'),
        ],
      ),
    );
  }
}

/// A solid chamfered label, loud enough to read at a glance.
class CornerTag extends StatelessWidget {
  const CornerTag({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onColor,
    this.trailing,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color onColor;
  final IconData? trailing;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration:
            ShapeDecoration(color: color, shape: const ChamferBorder(cut: 6)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: onColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(label.toUpperCase(),
                  style: context.txt.titleS.copyWith(
                      color: onColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w800),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: 4),
              Icon(trailing, size: 13, color: onColor),
            ],
          ],
        ),
      );
}

/// Initials (or photo) in a light eight-sided ring corner.
class CornerAvatar extends StatelessWidget {
  const CornerAvatar({super.key, required this.name, this.url, this.size = 42});

  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final shape = ChamferBorder(
      cut: size * 0.26,
      topRight: true,
      bottomLeft: true,
      side: BorderSide(color: c.gold, width: 1.5),
    );
    final initials = Center(
      child: Text(HvpAvatar.initialsOf(name),
          style: context.txt.titleM.copyWith(
              color: c.isDark ? c.goldBright : c.goldDeep,
              fontSize: size * 0.4)),
    );
    final photo = url;
    return Semantics(
      label: 'Ảnh đại diện của $name',
      image: true,
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: ShapeDecoration(color: c.surfaceHighest, shape: shape),
        child: photo == null || photo.isEmpty
            ? initials
            : CachedNetworkImage(
                imageUrl: photo,
                fit: BoxFit.cover,
                placeholder: (_, __) => initials,
                errorWidget: (_, __, ___) => initials,
              ),
      ),
    );
  }
}

/// One line of the attendance tab: corner colour, who, and the one thing that
/// matters. Results have their own tab.
class ExamRosterTile extends StatelessWidget {
  const ExamRosterTile({
    super.key,
    required this.member,
    this.onTap,
    this.leading,
    this.reviewOpen = true,
  });

  final RosterMember member;
  final VoidCallback? onTap;

  /// The check box of the multi selection; it takes the place of the avatar.
  final Widget? leading;

  /// Whether the session takes reviews now.
  final bool reviewOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final checkin = member.checkinAt;
    final percent = member.completionPercent;
    final sub = <String>[
      checkin != null ? 'Check-in ${formatTime(checkin)}' : member.memberCode,
      if (member.otherBranch) 'Khác chi nhánh',
    ].join(' · ');
    final onSolid = c.isDark ? c.bgDeep : c.surface;
    final score = percent == null ? '' : ' $percent%';
    final (Color corner, Widget tag) = switch (member.status) {
      SessionStatus.confirmedPass => (
          c.emerald,
          CornerTag(
              label: 'Đạt$score',
              icon: HvpIcons.checkCircle,
              color: c.emerald,
              onColor: onSolid)
        ),
      SessionStatus.confirmedFail => (
          c.red,
          CornerTag(
              label: 'Không đạt$score',
              icon: HvpIcons.xCircle,
              color: c.red,
              onColor: onSolid)
        ),
      SessionStatus.awaitingCoach => (
          c.amber,
          reviewOpen
              ? CornerTag(
                  label: 'Chấm ngay',
                  icon: HvpIcons.glove,
                  color: c.goldBright,
                  onColor: c.onGold)
              : RosterStatusChip(status: member.status)
        ),
      SessionStatus.upcoming => (
          c.borderStrong,
          const StatusChip(label: 'Chưa check-in', icon: HvpIcons.personOff)
        ),
      _ => (c.red, RosterStatusChip(status: member.status)),
    };
    return HvpCard(
      onTap: onTap,
      accent: corner,
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
      child: Row(
        children: <Widget>[
          leading ?? CornerAvatar(name: member.fullName, url: member.avatarUrl),
          const SizedBox(width: 10),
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
          ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 136), child: tag),
        ],
      ),
    );
  }
}
