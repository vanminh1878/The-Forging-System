import 'package:flutter/material.dart';

import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_sub_nav.dart';
import '../widgets/board_view.dart';
import '../widgets/results_view.dart';

/// Student screen "Bảng xếp hạng": the yearly DP board and the results of the
/// seasons already closed.
class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key, this.showResults = false});

  /// Opens on the results tab (a "Top 10" notification leads there).
  final bool showResults;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: showResults ? 1 : 0,
      child: const Scaffold(
        appBar: HvpAppBar(title: 'Bảng xếp hạng', titleIcon: HvpIcons.trophy),
        body: SafeArea(
          top: false,
          child: Column(
            children: <Widget>[
              HvpSubNav(
                items: <HvpSubNavItem>[
                  HvpSubNavItem(label: 'Mùa này', icon: HvpIcons.trophy),
                  HvpSubNavItem(label: 'Kết quả', icon: HvpIcons.history),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: <Widget>[BoardView(), ResultsView()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
