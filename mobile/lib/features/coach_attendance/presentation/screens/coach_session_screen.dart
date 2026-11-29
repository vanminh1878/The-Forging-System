import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_filter_chip.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../schedule/domain/schedule_dates.dart';
import '../../domain/coach_session.dart';
import '../../domain/roster_member.dart';
import '../coach_attendance_providers.dart';
import '../widgets/roster_tile.dart';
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

    return Scaffold(
      appBar: const HvpAppBar(title: 'Buổi tập', titleIcon: HvpIcons.glove),
      body: AsyncBody<List<RosterMember>>(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        builder: (context, members) {
          final shown = filter.apply(members);
          return HvpRefresh(
            onRefresh: () => ref.refresh(provider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: HvpLayout.tabPagePadding,
              children: <Widget>[
                SessionHeaderCard(session: session, members: members),
                const SizedBox(height: 12),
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
                      child: RosterTile(member: member),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }

  static IconData _icon(RosterFilter filter) => switch (filter) {
        RosterFilter.all => HvpIcons.users,
        RosterFilter.pending => HvpIcons.hourglass,
        RosterFilter.reviewed => HvpIcons.checks,
      };
}
