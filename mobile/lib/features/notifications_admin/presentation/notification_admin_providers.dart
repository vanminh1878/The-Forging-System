import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_providers.dart';
import '../../../core/state/submit_notifier.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../../fighter_record/domain/rank_models.dart';
import '../../fighter_record/presentation/providers/fighter_record_providers.dart';
import '../data/notification_admin_api.dart';
import '../data/notification_admin_repository_impl.dart';
import '../domain/notification_admin_repository.dart';
import '../domain/notification_template.dart';
import '../domain/template_catalog.dart';

/// Tests override this with a fake repository.
final notificationAdminRepositoryProvider =
    Provider<NotificationAdminRepository>(
  (ref) => NotificationAdminRepositoryImpl(
      NotificationAdminApi(ref.watch(apiClientProvider))),
);

/// Templates in catalog order.
final notificationTemplatesProvider =
    FutureProvider.autoDispose<List<NotificationTemplate>>((ref) async {
  ref.watch(currentUserIdProvider);
  final items =
      await ref.watch(notificationAdminRepositoryProvider).getTemplates();
  return TemplateCatalog.sorted(items);
});

/// Ranks a broadcast can target (`GET /ranks`).
final broadcastRanksProvider =
    FutureProvider.autoDispose<List<RankInfo>>((ref) {
  return ref.watch(fighterRecordRepositoryProvider).getRanks();
});

final templateSubmitProvider =
    NotifierProvider<SubmitNotifier, SubmitState>(SubmitNotifier.new);

final broadcastSubmitProvider =
    NotifierProvider<SubmitNotifier, SubmitState>(SubmitNotifier.new);
