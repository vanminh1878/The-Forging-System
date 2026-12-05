import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/design/hvp_context.dart';
import '../../../core/design/hvp_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_body.dart';
import '../../../core/widgets/dp_gauge.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/hvp_button.dart';
import '../../../core/widgets/hvp_card.dart';
import '../../../core/widgets/icon_label.dart';
import '../../../core/widgets/rank_badge.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/streak_flame.dart';
import '../domain/home_summary.dart';
import 'home_providers.dart';

class StudentHomeScreen extends ConsumerWidget {
  const StudentHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncBody<HomeSummary>(
        value: ref.watch(homeSummaryProvider),
        onRetry: () => ref.invalidate(homeSummaryProvider),
        builder: (_, home) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(homeSummaryProvider);
            await ref.read(homeSummaryProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
            children: <Widget>[
              Text('XIN CHÀO, ${home.fullName.toUpperCase()}',
                  style: context.txt.titleL),
              const SizedBox(height: 4),
              Text('Theo dõi hành trình luyện tập của bạn hôm nay.',
                  style: context.txt.bodySmall),
              const SizedBox(height: 16),
              _RankCard(home: home),
              const SizedBox(height: 12),
              Row(children: <Widget>[
                Expanded(child: _MarksCard(value: home.marksBalance)),
                const SizedBox(width: 10),
                Expanded(child: _StreakCard(weeks: home.streakWeeks)),
              ]),
              const SizedBox(height: 24),
              _ChallengesSection(challenges: home.openChallenges),
              const SizedBox(height: 24),
              _NextSessionSection(session: home.nextSession),
            ],
          ),
        ),
      );
}

class _RankCard extends StatelessWidget {
  const _RankCard({required this.home});
  final HomeSummary home;
  @override
  Widget build(BuildContext context) => HvpCard(
        onTap: () => context.push(StudentPaths.fighterRecord),
        highlighted: true,
        child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              RankBadge(rankOrder: home.rankOrder ?? 1, size: 66),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                    Text('HẠNG HIỆN TẠI', style: context.txt.caption),
                    Text(home.rankName ?? 'Chưa xếp hạng',
                        style: context.txt.titleM),
                    const SizedBox(height: 10),
                    DpGauge(
                        current: home.dpBalance,
                        target: home.nextRankThreshold ?? home.dpBalance,
                        height: 8),
                  ])),
            ]),
      );
}

class _MarksCard extends StatelessWidget {
  const _MarksCard({required this.value});
  final int value;
  @override
  Widget build(BuildContext context) => HvpCard(
        onTap: () => context.go(StudentPaths.armory),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(HvpIcons.coins),
              const SizedBox(height: 8),
              Text(formatInt(value), style: context.txt.displayS),
              Text('MARKS KHẢ DỤNG', style: context.txt.caption),
            ]),
      );
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.weeks});
  final int weeks;
  @override
  Widget build(BuildContext context) => HvpCard(
        onTap: () => context.push(StudentPaths.streak),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              StreakFlame(weeks: weeks, size: 30, showLabel: false),
              const SizedBox(height: 8),
              Text('$weeks tuần', style: context.txt.displayS),
              Text('CHUỖI TẬP', style: context.txt.caption),
            ]),
      );
}

class _ChallengesSection extends StatelessWidget {
  const _ChallengesSection({required this.challenges});
  final List<HomeChallenge> challenges;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        const SectionHeader(title: 'Thử thách đang mở', icon: HvpIcons.flag),
        const SizedBox(height: 8),
        if (challenges.isEmpty)
          const EmptyState(
              icon: HvpIcons.flag,
              title: 'Chưa có thử thách đang mở',
              message: 'Các thử thách mới sẽ xuất hiện tại đây.')
        else
          for (final challenge in challenges)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HvpCard(
                  onTap: () => context.push(StudentPaths.challenges),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(challenge.title, style: context.txt.titleS),
                        const SizedBox(height: 6),
                        Text(
                            '${challenge.progressValue ?? 0} / ${challenge.target} · +${formatInt(challenge.rewardDp)} DP · +${formatInt(challenge.rewardMarks)} Marks',
                            style: context.txt.bodySmall),
                      ])),
            ),
      ]);
}

class _NextSessionSection extends StatelessWidget {
  const _NextSessionSection({required this.session});
  final HomeSession? session;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        const SectionHeader(
            title: 'Buổi tập tiếp theo', icon: HvpIcons.calendar),
        const SizedBox(height: 8),
        if (session == null)
          const EmptyState(
              icon: HvpIcons.calendar,
              title: 'Chưa có buổi tập sắp tới',
              message: 'Xem lịch tập để cập nhật các buổi mới.')
        else
          HvpCard(
              onTap: () => context.go(StudentPaths.schedule),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(session!.title ?? 'Buổi tập',
                        style: context.txt.titleS),
                    const SizedBox(height: 6),
                    IconLabel(
                        icon: HvpIcons.clock,
                        label:
                            '${formatDateTime(session!.startsAt)} · ${session!.branchName}'),
                    IconLabel(icon: HvpIcons.user, label: session!.coachName),
                    const SizedBox(height: 12),
                    HvpButton.primary(
                        label: 'Mở Check-in',
                        icon: HvpIcons.scan,
                        small: true,
                        onPressed: () => context.go(StudentPaths.checkin)),
                  ])),
      ]);
}
