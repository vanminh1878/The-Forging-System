import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/network_providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../data/leaderboard_api.dart';
import '../../data/leaderboard_repository_impl.dart';
import '../../domain/leaderboard.dart';
import '../../domain/leaderboard_repository.dart';

/// Tests override this with a fake repository.
final leaderboardRepositoryProvider = Provider<LeaderboardRepository>(
  (ref) =>
      LeaderboardRepositoryImpl(LeaderboardApi(ref.watch(apiClientProvider))),
);

/// Watching the user id drops the cached board (and "my place") on account switch.
final currentBoardProvider = FutureProvider.autoDispose<YearlyBoard?>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(leaderboardRepositoryProvider).currentBoard();
});
