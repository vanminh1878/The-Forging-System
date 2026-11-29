import '../../../core/network/api_client.dart';

/// Raw endpoint calls (see docs/api/schedule.md and docs/api/attendance.md).
class CoachAttendanceApi {
  CoachAttendanceApi(this._api);

  final ApiClient _api;

  Future<ApiEnvelope> sessions({required String view, required String date}) =>
      _api.get('/coach/sessions',
          query: <String, dynamic>{'view': view, 'date': date});

  Future<ApiEnvelope> roster(String sessionId) =>
      _api.get('/coach/sessions/$sessionId/roster');

  Future<ApiEnvelope> reviewMany(String sessionId, Object body) =>
      _api.post('/coach/sessions/$sessionId/attendances/bulk', body: body);
}
