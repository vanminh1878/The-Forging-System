import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../../schedule/domain/schedule_dates.dart';
import '../../domain/work_log.dart';
import '../work_log_providers.dart';
import 'session_outcome.dart';

/// "Kết quả buổi tập" of the learner's session screen (ATT-16): completion
/// status, points and the coach note. Shows nothing for a session that has no
/// record yet.
class SessionResultSection extends ConsumerWidget {
  const SessionResultSection(
      {super.key, required this.sessionId, required this.date});

  final String sessionId;

  /// `YYYY-MM-DD` of the session.
  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = parseIsoDay(date);
    if (day == null) return const SizedBox.shrink();
    final provider = workLogEntryProvider((sessionId: sessionId, day: day));
    return ref.watch(provider).when(
          skipLoadingOnRefresh: true,
          loading: () => const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(),
          ),
          error: (error, _) => Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                InlineBanner(
                    title: 'Không tải được kết quả buổi tập',
                    message: errorMessage(error)),
                const SizedBox(height: 8),
                HvpButton.secondary(
                  label: 'Tải lại kết quả',
                  icon: HvpIcons.retry,
                  small: true,
                  onPressed: () => ref.invalidate(provider),
                ),
              ],
            ),
          ),
          data: (entry) => entry == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _ResultCard(entry: entry),
                ),
        );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.entry});

  final WorkLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final points = <String>[
      if (entry.dpAwarded > 0) '+${formatInt(entry.dpAwarded)} DP',
      if (entry.marksAwarded > 0) '+${formatInt(entry.marksAwarded)} Marks',
    ].join(' · ');
    return HvpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconLabel(
              icon: HvpIcons.checks,
              iconSize: 18,
              label: 'KẾT QUẢ BUỔI TẬP',
              style: t.label),
          const SizedBox(height: 6),
          Text(resultSummary(entry), style: t.bodyL),
          if (points.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            IconLabel(
                icon: HvpIcons.coins,
                iconColor: c.emerald,
                label: points,
                style: t.titleS),
          ],
          SessionOutcome(entry: entry),
        ],
      ),
    );
  }
}
