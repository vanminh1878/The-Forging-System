import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_providers.dart';
import '../../../core/state/submit_notifier.dart';
import '../../../core/utils/formatters.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../data/leaderboard_admin_api.dart';
import '../data/leaderboard_admin_repository_impl.dart';
import '../domain/leaderboard_admin.dart';
import '../domain/leaderboard_admin_repository.dart';

/// Tests override this with a fake repository.
final leaderboardAdminRepositoryProvider = Provider<LeaderboardAdminRepository>(
  (ref) => LeaderboardAdminRepositoryImpl(
    LeaderboardAdminApi(ref.watch(apiClientProvider)),
  ),
);

/// The year in Vietnam; overridden in tests. The server has the last word on
/// which seasons can be created.
final leaderboardYearProvider = Provider<int>(
  (ref) => toVietnamTime(DateTime.now()).year,
);

final adminSeasonsProvider =
    FutureProvider.autoDispose<List<AdminSeason>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(leaderboardAdminRepositoryProvider).seasons();
});

final adminWinnersProvider =
    FutureProvider.autoDispose.family<AdminSeasonWinners, int>((ref, year) {
  ref.watch(currentUserIdProvider);
  return ref.watch(leaderboardAdminRepositoryProvider).winners(year);
});

/// Saving prizes and handing one over each run through the same reason sheet.
final leaderboardAdminSubmitProvider =
    NotifierProvider<SubmitNotifier, SubmitState>(SubmitNotifier.new);
