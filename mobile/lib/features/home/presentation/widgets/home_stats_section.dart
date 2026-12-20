import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/streak_flame.dart';
import 'home_card.dart';

class HomeStatsSection extends StatelessWidget {
  const HomeStatsSection(
      {super.key, required this.marks, required this.streakWeeks});

  final int marks;
  final int streakWeeks;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: HomeCard(
                onTap: () => context.go(StudentPaths.armory),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(HvpIcons.coins),
                      const SizedBox(height: 8),
                      Text(formatInt(marks), style: context.txt.displayS),
                      Text('MARKS KHẢ DỤNG', style: context.txt.caption),
                    ]),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: HomeCard(
                onTap: () => context.push(StudentPaths.streak),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StreakFlame(
                          weeks: streakWeeks, size: 30, showLabel: false),
                      const SizedBox(height: 8),
                      Text('$streakWeeks tuần', style: context.txt.displayS),
                      Text('CHUỖI TẬP', style: context.txt.caption),
                    ]),
              ),
            ),
          ],
        ),
      );
}
