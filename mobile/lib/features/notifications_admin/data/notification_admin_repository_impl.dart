import '../../../core/utils/json_utils.dart';
import '../domain/broadcast.dart';
import '../domain/notification_admin_repository.dart';
import '../domain/notification_template.dart';
import 'notification_admin_api.dart';

class NotificationAdminRepositoryImpl implements NotificationAdminRepository {
  NotificationAdminRepositoryImpl(this._api);

  final NotificationAdminApi _api;

  @override
  Future<List<NotificationTemplate>> getTemplates() async {
    final res = await _api.templates();
    return res.dataList.map((e) {
      final j = asMap(e);
      return NotificationTemplate(
        eventType: str(j, 'eventType'),
        title: str(j, 'title'),
        body: str(j, 'body'),
        isEnabled: boolOf(j, 'isEnabled'),
      );
    }).toList(growable: false);
  }

  @override
  Future<void> updateTemplate(String eventType, TemplateUpdate update) =>
      _api.updateTemplate(eventType, <String, dynamic>{
        'title': update.title.trim(),
        'body': update.body.trim(),
        'isEnabled': update.isEnabled,
      });

  @override
  Future<BroadcastResult> sendBroadcast(BroadcastInput input) async {
    final res = await _api.broadcast(<String, dynamic>{
      'scope': input.scope.name,
      if (input.scope == BroadcastScope.branch) 'branchId': input.branchId,
      if (input.scope == BroadcastScope.rank) 'rankId': input.rankId,
      'title': input.title.trim(),
      'body': input.body.trim(),
    });
    return BroadcastResult(audienceCount: intOf(res.dataMap, 'audienceCount'));
  }
}
