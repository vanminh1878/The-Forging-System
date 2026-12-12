import 'broadcast.dart';
import 'notification_template.dart';

/// Admin side of notifications: templates and broadcasts (ADM-07).
abstract class NotificationAdminRepository {
  Future<List<NotificationTemplate>> getTemplates();

  Future<void> updateTemplate(String eventType, TemplateUpdate update);

  Future<BroadcastResult> sendBroadcast(BroadcastInput input);
}
