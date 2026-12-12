import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../notifications/presentation/notifications_screen.dart';

/// Admin "Thông báo" tab: the ways into templates and broadcast above the
/// shared admin inbox.
class AdminNotificationsTab extends StatelessWidget {
  const AdminNotificationsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              HvpButton.gold(
                label: 'Gửi thông báo chung',
                icon: HvpIcons.send,
                small: true,
                expand: true,
                onPressed: () =>
                    context.push<void>(AdminPaths.notificationBroadcast),
              ),
              const SizedBox(height: 8),
              HvpButton.secondary(
                label: 'Mẫu thông báo',
                icon: HvpIcons.pencil,
                small: true,
                expand: true,
                onPressed: () =>
                    context.push<void>(AdminPaths.notificationTemplates),
              ),
            ],
          ),
        ),
        const Expanded(
          child: NotificationsScreen(
              enableTargets: false,
              enableIndividualRead: false,
              embedded: true),
        ),
      ],
    );
  }
}
