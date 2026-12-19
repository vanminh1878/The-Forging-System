import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/design/hvp_context.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_body.dart';
import '../../../core/widgets/dp_gauge.dart';
import '../../../core/widgets/rank_badge.dart';
import '../../membership/presentation/providers/membership_providers.dart';
import '../domain/home_summary.dart';
import 'home_providers.dart';
import 'widgets/home_card.dart';
import 'widgets/home_challenges_section.dart';
import 'widgets/home_loading.dart';
import 'widgets/home_membership_section.dart';
import 'widgets/home_next_session_section.dart';
import 'widgets/home_stats_section.dart';

class StudentHomeScreen extends ConsumerWidget {
  const StudentHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membership = ref.watch(myMembershipProvider);
    return AsyncBody<HomeSummary>(
      value: ref.watch(homeSummaryProvider),
      loading: const HomeLoading(),
      onRetry: () => ref.invalidate(homeSummaryProvider),
      builder: (_, home) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(homeSummaryProvider);
          ref.invalidate(myMembershipProvider);
          await Future.wait([
            ref
                .read(homeSummaryProvider.future)
                .then<void>((_) {}, onError: (Object _, StackTrace __) {}),
            ref
                .read(myMembershipProvider.future)
                .then<void>((_) {}, onError: (Object _, StackTrace __) {}),
          ]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
          children: <Widget>[
            Text('Xin chào, ${home.fullName}', style: context.txt.titleL),
            const SizedBox(height: 16),
            HomeMembershipSection(value: membership),
            const SizedBox(height: 12),
            _RankCard(home: home),
            const SizedBox(height: 12),
            HomeStatsSection(
                marks: home.marksBalance, streakWeeks: home.streakWeeks),
            const SizedBox(height: 24),
            HomeChallengesSection(challenges: home.openChallenges),
            const SizedBox(height: 24),
            HomeNextSessionSection(session: home.nextSession),
          ],
        ),
      ),
    );
  }
}

class _RankCard extends StatelessWidget {
  const _RankCard({required this.home});
  final HomeSummary home;
  @override
  Widget build(BuildContext context) => HomeCard(
        onTap: () => context.push(StudentPaths.fighterRecord),
        highlighted: true,
        child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (home.rankOrder != null) ...[
                RankBadge(rankOrder: home.rankOrder!, size: 66),
                const SizedBox(width: 14),
              ],
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                    Text('HẠNG HIỆN TẠI', style: context.txt.caption),
                    Text(home.rankName ?? 'Chưa xếp hạng',
                        style: context.txt.titleM),
                    const SizedBox(height: 10),
                    if (home.nextRankThreshold != null)
                      DpGauge(
                          current: home.dpBalance,
                          target: home.nextRankThreshold!,
                          height: 8)
                    else
                      Text('${formatInt(home.dpBalance)} DP',
                          style: context.txt.bodySmall),
                  ])),
            ]),
      );
}
