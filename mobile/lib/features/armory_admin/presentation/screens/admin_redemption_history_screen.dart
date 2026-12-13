import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';

import '../../../reception_gifts/presentation/gift_handover_tab.dart';

class AdminRedemptionHistoryScreen extends StatelessWidget {
  const AdminRedemptionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        appBar: _HistoryAppBar(),
        body: GiftHandoverTab(readOnly: true),
      );
}

class _HistoryAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _HistoryAppBar();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
        leading: BackButton(
            onPressed: () => context.canPop()
                ? context.pop()
                : context.go(AdminPaths.dashboard)),
        title: const Text('Lịch sử đổi quà'),
      );
}
