import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_providers.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../data/work_log_repository_impl.dart';
import '../domain/work_log.dart';

/// Tests override this with a fake repository.
final workLogRepositoryProvider = Provider<WorkLogRepository>(
  (ref) => WorkLogRepositoryImpl(ref.watch(apiClientProvider)),
);

/// The filter of the work log; a new filter starts on page 1.
class WorkLogQueryNotifier extends Notifier<WorkLogQuery> {
  @override
  WorkLogQuery build() {
    ref.watch(currentUserIdProvider);
    return const WorkLogQuery();
  }

  void setStatus(WorkLogStatus status) =>
      state = WorkLogQuery(status: status, from: state.from, to: state.to);

  void setRange(DateTime? from, DateTime? to) =>
      state = WorkLogQuery(status: state.status, from: from, to: to);

  void setPage(int page) => state = WorkLogQuery(
      status: state.status, from: state.from, to: state.to, page: page);

  void clear() => state = const WorkLogQuery();
}

final workLogQueryProvider =
    NotifierProvider<WorkLogQueryNotifier, WorkLogQuery>(
        WorkLogQueryNotifier.new);

/// The record of one session, found among the learner's sessions of that day;
/// null when there is none.
final workLogEntryProvider = FutureProvider.autoDispose
    .family<WorkLogEntry?, ({String sessionId, DateTime day})>(
        (ref, key) async {
  ref.watch(currentUserIdProvider);
  final page = await ref
      .watch(workLogRepositoryProvider)
      .fetch(WorkLogQuery(from: key.day, to: key.day));
  return page.items.where((e) => e.sessionId == key.sessionId).firstOrNull;
});

final workLogProvider =
    FutureProvider.autoDispose.family<WorkLogPage, WorkLogQuery>((ref, query) {
  ref.watch(currentUserIdProvider);
  return ref.watch(workLogRepositoryProvider).fetch(query);
});
