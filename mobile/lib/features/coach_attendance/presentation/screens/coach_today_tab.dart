import 'package:flutter/material.dart';

import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_sub_nav.dart';
import 'coach_today_view.dart';
import 'coach_week_view.dart';

/// "Hôm nay" tab of the coach shell: today's sessions, or any day of a week.
class CoachTodayTab extends StatelessWidget {
  const CoachTodayTab({super.key});

  @override
  Widget build(BuildContext context) => const HvpSubTabs(
        items: <HvpSubNavItem>[
          HvpSubNavItem(label: 'Hôm nay', icon: HvpIcons.calendarCheck),
          HvpSubNavItem(label: 'Lịch tuần', icon: HvpIcons.weekView),
        ],
        children: <Widget>[CoachTodayView(), CoachWeekView()],
      );
}
