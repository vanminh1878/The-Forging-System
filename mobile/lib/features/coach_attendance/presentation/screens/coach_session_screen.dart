import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_filter_chip.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../../core/widgets/hvp_sub_nav.dart';
import '../../../schedule/domain/schedule_dates.dart';
import '../../domain/academy.dart';
import '../../domain/coach_session.dart';
import '../../domain/review.dart';
import '../../domain/roster_member.dart';
import '../coach_attendance_providers.dart';
import '../widgets/academy_results_view.dart';
import '../widgets/bulk_review_sheet.dart';
import '../widgets/exam_widgets.dart';
import '../widgets/member_review_sheet.dart';
import '../widgets/roster_tile.dart';
import '../widgets/selection_bar.dart';
import '../widgets/session_header_card.dart';

/// One of my sessions: its learners, filtered by review state (ATT-11).
class CoachSessionScreen extends ConsumerWidget {
  const CoachSessionScreen({super.key, required this.sessionId, this.date});

  final String sessionId;

  /// `YYYY-MM-DD` of the session, from the link.
  final String? date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = coachRosterProvider(sessionId);
    final day = parseIsoDay(date);
    final CoachSession? session = day == null
        ? null
        : ref
            .watch(coachDaySessionsProvider(day))
            .valueOrNull
            ?.where((s) => s.sessionId == sessionId)
            .firstOrNull;
    final filter = ref.watch(rosterFilterProvider(sessionId));
    final select = ref.read(rosterFilterProvider(sessionId).notifier);
    final selected = ref.watch(rosterSelectionProvider(sessionId));
    final selection = ref.read(rosterSelectionProvider(sessionId).notifier);
    final block = reviewBlockOf(session, ref.watch(coachClockProvider)());
    final blockedReason = switch (block) {
      null => null,
      ReviewBlock.cancelled => 'Buổi tập đã bị huỷ nên không đánh giá được.',
      ReviewBlock.notStarted =>
        'Chỉ đánh giá được từ giờ bắt đầu buổi (${formatTime(session!.startsAt)}).',
    };
    final academy = session != null && takesAcademyResult(session);
    final everyone = ref.watch(provider).valueOrNull ?? const <RosterMember>[];
    final picked = selected == null || block != null
        ? const <RosterMember>[]
        : everyone
            .where((m) => m.canReview && selected.contains(m.memberId))
            .toList(growable: false);

    return Scaffold(
      appBar: const HvpAppBar(title: 'Buổi tập', titleIcon: HvpIcons.glove),
      // With tabs the bar belongs to the attendance tab, not to the screen.
      bottomNavigationBar: academy || selected == null || block != null
          ? null
          : SelectionActionBar(
              count: picked.length,
              onReview: () => _reviewSelected(context, ref, picked),
            ),
      body: AsyncBody<List<RosterMember>>(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        builder: (context, members) {
          final shown = filter.apply(members);
          final waiting = <String>{
            for (final m in members)
              if (!m.isReviewed) m.memberId,
          };
          final allWaitingPicked = waiting.isNotEmpty &&
              selected != null &&
              selected.containsAll(waiting);
          final filters = academy ? _attendanceFilters : RosterFilter.values;
          final roster = HvpRefresh(
            onRefresh: () => ref.refresh(provider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: HvpLayout.tabPagePadding,
              children: <Widget>[
                if (academy)
                  ExamHeader(session: session, members: members)
                else
                  SessionHeaderCard(session: session, members: members),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    for (final f in filters)
                      HvpFilterChip(
                        label: academy
                            ? '${f == RosterFilter.pending ? 'Chờ' : f.label} ${f.apply(members).length}'
                            : '${f.label} (${f.apply(members).length})',
                        icon: _icon(f),
                        selected: f == filter,
                        onSelected: () => select.state = f,
                      ),
                    // Exam sessions keep the button on the filter row.
                    if (academy && selected == null && blockedReason == null)
                      TextButton.icon(
                        onPressed: members.any((m) => m.canReview)
                            ? () => selection.state = <String>{}
                            : null,
                        icon: const Icon(HvpIcons.boxOn, size: 18),
                        label: const Text('Chọn nhiều'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (members.isNotEmpty &&
                    (!academy ||
                        selected != null ||
                        blockedReason != null)) ...<Widget>[
                  SelectionToolbar(
                    selecting: selected != null,
                    allPendingSelected: allWaitingPicked,
                    blockedReason: blockedReason,
                    onStart: members.any((m) => m.canReview)
                        ? () => selection.state = <String>{}
                        : null,
                    onDone: () => selection.state = null,
                    onToggleAll: () => selection.state =
                        allWaitingPicked ? <String>{} : waiting,
                  ),
                  const SizedBox(height: 8),
                ],
                if (members.isEmpty)
                  EmptyState(
                    icon: HvpIcons.users,
                    title: 'Chưa có học viên',
                    message: 'Buổi này chưa có học viên đăng ký.',
                    actionLabel: 'Tải lại',
                    onAction: () => ref.invalidate(provider),
                  )
                else if (shown.isEmpty)
                  EmptyState(
                    icon: _icon(filter),
                    title: 'Không có học viên trong nhóm này',
                    actionLabel: 'Xem tất cả',
                    onAction: () => select.state = RosterFilter.all,
                  )
                else
                  for (final member in shown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _tile(context, ref,
                          member: member,
                          compact: academy,
                          selected: block != null ? null : selected,
                          blocked: block != null),
                    ),
              ],
            ),
          );
          if (!academy) return roster;
          return HvpSubTabs(
            items: const <HvpSubNavItem>[
              HvpSubNavItem(label: 'Điểm danh', icon: HvpIcons.checks),
              HvpSubNavItem(label: 'Kết quả', icon: HvpIcons.trophy),
            ],
            children: <Widget>[
              Column(
                children: <Widget>[
                  Expanded(child: roster),
                  if (selected != null && block == null)
                    SelectionActionBar(
                      count: picked.length,
                      onReview: () => _reviewSelected(context, ref, picked),
                    ),
                ],
              ),
              Builder(
                builder: (tabContext) => AcademyResultsView(
                  sessionId: sessionId,
                  members: members,
                  blockedReason: blockedReason,
                  onRefresh: () => ref.refresh(provider.future),
                  onShowAttendance: () =>
                      DefaultTabController.of(tabContext).animateTo(0),
                  onSaved: (outcome) {
                    if (!context.mounted) return;
                    refreshAfterReview(ref, sessionId);
                    showAcademyOutcome(context, outcome, members);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// One learner; [selected] is null when not picking several.
  Widget _tile(
    BuildContext context,
    WidgetRef ref, {
    required RosterMember member,
    required bool compact,
    required Set<String>? selected,
    required bool blocked,
  }) {
    final VoidCallback? onTap;
    Widget? leading;
    if (selected == null) {
      onTap = blocked
          ? null
          : () =>
              reviewMember(context, ref, sessionId: sessionId, member: member);
    } else {
      onTap = member.canReview ? () => _toggle(ref, member.memberId) : null;
      leading = Checkbox(
        value: selected.contains(member.memberId),
        semanticLabel: 'Chọn ${member.fullName}',
        onChanged:
            member.canReview ? (_) => _toggle(ref, member.memberId) : null,
      );
    }
    return compact
        ? ExamRosterTile(
            member: member,
            onTap: onTap,
            leading: leading,
            reviewOpen: !blocked)
        : RosterTile(member: member, onTap: onTap, leading: leading);
  }

  void _toggle(WidgetRef ref, String memberId) {
    final selection = ref.read(rosterSelectionProvider(sessionId).notifier);
    final next = <String>{...?selection.state};
    if (!next.remove(memberId)) next.add(memberId);
    selection.state = next;
  }

  Future<void> _reviewSelected(
      BuildContext context, WidgetRef ref, List<RosterMember> members) async {
    final outcome = await showBulkReviewSheet(context, ref,
        sessionId: sessionId, members: members);
    if (outcome == null || !context.mounted) return;
    ref.read(rosterSelectionProvider(sessionId).notifier).state = null;
    refreshAfterReview(ref, sessionId);
    await showBulkResult(context, outcome, members);
  }

  /// The attendance tab of an exam session keeps the two filters that matter.
  static const List<RosterFilter> _attendanceFilters = <RosterFilter>[
    RosterFilter.all,
    RosterFilter.pending,
  ];

  static IconData _icon(RosterFilter filter) => switch (filter) {
        RosterFilter.all => HvpIcons.users,
        RosterFilter.pending => HvpIcons.hourglass,
        RosterFilter.reviewed => HvpIcons.checks,
      };
}
