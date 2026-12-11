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

  Future<ApiEnvelope> review(String sessionId, String memberId, Object body) =>
      _api.put('/coach/sessions/$sessionId/attendances/$memberId', body: body);

  Future<ApiEnvelope> saveNote(
          String sessionId, String memberId, String note) =>
      _api.put('/coach/sessions/$sessionId/attendances/$memberId/note',
          body: <String, dynamic>{'note': note});

  Future<ApiEnvelope> academyResult(
          String sessionId, String memberId, Object body) =>
      _api.put(
          '/coach/sessions/$sessionId/attendances/$memberId/academy-result',
          body: body);

  Future<ApiEnvelope> academyResults(String sessionId, Object body) =>
      _api.post('/coach/sessions/$sessionId/academy-results/bulk', body: body);

  Future<ApiEnvelope> attitudeQuota() => _api.get('/coach/attitude-quota');

  Future<ApiEnvelope> history(Map<String, dynamic> query) =>
      _api.get('/coach/attendance-history', query: query);
}
