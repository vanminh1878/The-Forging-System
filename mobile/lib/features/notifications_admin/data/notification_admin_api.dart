import '../../../core/network/api_client.dart';

/// Endpoints of `notification.routes.ts`, ADMIN / SUPER_ADMIN only.
class NotificationAdminApi {
  NotificationAdminApi(this._api);

  final ApiClient _api;

  Future<ApiEnvelope> templates() => _api.get('/admin/notifications/templates');

  Future<ApiEnvelope> updateTemplate(
          String eventType, Map<String, dynamic> body) =>
      _api.put(
          '/admin/notifications/templates/${Uri.encodeComponent(eventType)}',
          body: body);

  Future<ApiEnvelope> broadcast(Map<String, dynamic> body) =>
      _api.post('/admin/notifications/broadcast', body: body);
}
