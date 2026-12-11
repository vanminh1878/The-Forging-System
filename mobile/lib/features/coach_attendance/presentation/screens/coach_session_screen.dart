import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_filter_chip.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../schedule/domain/schedule_dates.dart';
import '../../domain/academy.dart';
import '../../domain/coach_session.dart';
import '../../domain/review.dart';
import '../../domain/roster_member.dart';
import '../coach_attendance_providers.dart';
import '../widgets/academy_bulk_sheet.dart';
import '../widgets/academy_result_sheet.dart';
import '../widgets/bulk_review_sheet.dart';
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
      bottomNavigationBar: selected == null || block != null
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
          return HvpRefresh(
            onRefresh: () => ref.refresh(provider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: HvpLayout.tabPagePadding,
              children: <Widget>[
                SessionHeaderCard(session: session, members: members),
                const SizedBox(height: 12),
                if (academy &&
                    block == null &&
                    selected == null &&
                    members.any(canRecordAcademy)) ...<Widget>[
                  HvpButton.gold(
                    label: 'Nhập kết quả cả buổi',
                    icon: HvpIcons.list,
                    expand: true,
                    onPressed: () => recordAcademyResults(context, ref,
                        sessionId: sessionId,
                        members: members
                            .where(canRecordAcademy)
                            .take(academyBatchLimit)
                            .toList(growable: false)),
                  ),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: <Widget>[
                    for (final f in RosterFilter.values)
                      HvpFilterChip(
                        label: '${f.label} (${f.apply(members).length})',
                        icon: _icon(f),
                        selected: f == filter,
                        onSelected: () => select.state = f,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (members.isNotEmpty) ...<Widget>[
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
                      child: selected == null || block != null
                          ? RosterTile(
                              member: member,
                              showAcademy: academy,
                              onAcademy: academy &&
                                      block == null &&
                                      canRecordAcademy(member)
                                  ? () => recordAcademyResult(context, ref,
                                      sessionId: sessionId, member: member)
                                  : null,
                              onTap: block != null
                                  ? null
                                  : () => reviewMember(context, ref,
                                      sessionId: sessionId, member: member),
                            )
                          : RosterTile(
                              member: member,
                              showAcademy: academy,
                              leading: Checkbox(
                                value: selected.contains(member.memberId),
                                semanticLabel: 'Chọn ${member.fullName}',
                                onChanged: member.canReview
                                    ? (_) => _toggle(ref, member.memberId)
                                    : null,
                              ),
                              onTap: member.canReview
                                  ? () => _toggle(ref, member.memberId)
                                  : null,
                            ),
                    ),
              ],
            ),
          );
        },
      ),
    );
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

  static IconData _icon(RosterFilter filter) => switch (filter) {
        RosterFilter.all => HvpIcons.users,
        RosterFilter.pending => HvpIcons.hourglass,
        RosterFilter.reviewed => HvpIcons.checks,
      };
}
