import 'package:flutter/material.dart';

import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../domain/rank_trial.dart';

class RankTrialStatusChip extends StatelessWidget {
  const RankTrialStatusChip({super.key, required this.status});

  final RankTrialStatus status;

  @override
  Widget build(BuildContext context) {
    final (ChipTone tone, IconData icon) = switch (status) {
      RankTrialStatus.pending || RankTrialStatus.scheduled => (
          ChipTone.warning,
          HvpIcons.hourglass
        ),
      RankTrialStatus.passed => (ChipTone.success, HvpIcons.checkCircle),
      RankTrialStatus.failed => (ChipTone.danger, HvpIcons.xCircle),
      RankTrialStatus.cancelled || RankTrialStatus.unknown => (
          ChipTone.neutral,
          HvpIcons.info
        ),
    };
    return StatusChip(label: status.label, tone: tone, icon: icon);
  }
}
