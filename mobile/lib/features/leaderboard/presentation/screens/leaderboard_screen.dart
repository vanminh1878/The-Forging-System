import 'package:flutter/material.dart';

import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../widgets/board_view.dart';

/// Student screen "Bảng xếp hạng": the yearly DP board.
class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: HvpAppBar(title: 'Bảng xếp hạng', titleIcon: HvpIcons.trophy),
      body: SafeArea(top: false, child: BoardView()),
    );
  }
}
