import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/home_summary.dart';
import 'home_card.dart';

class HomeChallengesSection extends StatelessWidget {
  const HomeChallengesSection({super.key, required this.challenges});

  final List<HomeChallenge> challenges;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: 'Thử thách đang mở', icon: HvpIcons.flag),
          const SizedBox(height: 8),
          if (challenges.isEmpty)
            const EmptyState(
              icon: HvpIcons.flag,
              title: 'Chưa có thử thách đang mở',
              message: 'Các thử thách mới sẽ xuất hiện tại đây.',
            )
          else
            for (final challenge in challenges.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: HomeCard(
                  onTap: () => context.push(StudentPaths.challenges),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(challenge.title, style: context.txt.titleS),
                      if (challenge.description != null &&
                          challenge.description!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(challenge.description!,
                            style: context.txt.bodySmall),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        '${challenge.progressValue == null ? 'Chưa có tiến độ' : '${challenge.progressValue} / ${challenge.target}'} · +${formatInt(challenge.rewardDp)} DP · +${formatInt(challenge.rewardMarks)} Marks',
                        style: context.txt.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
        ],
      );
}
