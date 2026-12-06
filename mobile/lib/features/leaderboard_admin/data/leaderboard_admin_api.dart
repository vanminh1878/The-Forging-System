import '../../../core/network/api_client.dart';

/// Raw admin calls of the leaderboard (backend `leaderboard.routes.ts`).
class LeaderboardAdminApi {
  LeaderboardAdminApi(this._client);

  final ApiClient _client;

  Future<ApiEnvelope> seasons() => _client.get('/admin/leaderboard/seasons');

  Future<ApiEnvelope> savePrizes(int year, Map<String, dynamic> body) =>
      _client.put('/admin/leaderboard/seasons/$year', body: body);

  Future<ApiEnvelope> winners(int year) =>
      _client.get('/admin/leaderboard/seasons/$year/winners');

  Future<ApiEnvelope> award(String winnerId, String note) => _client.post(
        '/admin/leaderboard/winners/$winnerId/award',
        body: <String, dynamic>{'note': note},
      );
}
