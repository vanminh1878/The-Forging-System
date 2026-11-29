import 'package:flutter/material.dart';

import '../../../core/design/hvp_icons.dart';
import '../../../core/widgets/hvp_app_bar.dart';
import 'admin_settings_group.dart';

/// Admin: which app build is current on each store, and which is too old to use.
class AppVersionSettingsScreen extends StatelessWidget {
  const AppVersionSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        appBar:
            HvpAppBar(title: 'Phiên bản ứng dụng', titleIcon: HvpIcons.arrowUp),
        body: AdminSettingsGroup(group: 'NOTIFICATION'),
      );
}
