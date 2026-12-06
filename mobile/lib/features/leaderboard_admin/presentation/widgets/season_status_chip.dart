import 'package:flutter/material.dart';

import '../../../../core/widgets/status_chip.dart';
import '../../../leaderboard/domain/leaderboard.dart';

class SeasonStatusChip extends StatelessWidget {
  const SeasonStatusChip({super.key, required this.status});

  final SeasonStatus status;

  @override
  Widget build(BuildContext context) {
    final (String label, ChipTone tone) = switch (status) {
      SeasonStatus.upcoming => ('Sắp diễn ra', ChipTone.info),
      SeasonStatus.active => ('Đang diễn ra', ChipTone.success),
      SeasonStatus.closed => ('Đã chốt', ChipTone.neutral),
    };
    return StatusChip(label: label, tone: tone);
  }
}
