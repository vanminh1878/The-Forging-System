import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/fireworks.dart';
import '../../domain/rank_models.dart';
import '../../domain/rank_rules.dart';
import '../providers/fighter_record_providers.dart';

/// Fires fireworks + a strong haptic when a reload shows a higher rank than
/// before. Place it in a `Stack` above the tabs; it ignores touches and
/// renders nothing while idle.
class RankUpCelebration extends ConsumerStatefulWidget {
  const RankUpCelebration({super.key});

  @override
  ConsumerState<RankUpCelebration> createState() => _RankUpCelebrationState();
}

class _RankUpCelebrationState extends ConsumerState<RankUpCelebration> {
  /// Counts the celebrations so that each one restarts the show.
  int _show = 0;
  bool _active = false;

  void _celebrate() {
    Haptics.heavy();
    setState(() {
      _show++;
      _active = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<RankProgress>>(rankProgressProvider, (previous, next) {
      final after = next.valueOrNull;
      if (after != null && isRankUp(previous?.valueOrNull, after)) _celebrate();
    });
    if (!_active) return const SizedBox.shrink();
    return Fireworks(
      key: ValueKey<int>(_show),
      onCompleted: () => setState(() => _active = false),
    );
  }
}
