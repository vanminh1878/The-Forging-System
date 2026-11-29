import '../../../core/network/api_client.dart';

/// Raw calls of the leaderboard (backend `leaderboard.routes.ts`).
class LeaderboardApi {
  LeaderboardApi(this._client);

  final ApiClient _client;

  Future<ApiEnvelope> board({required int top}) =>
      _client.get('/leaderboard/dp', query: <String, dynamic>{'top': top});

  Future<ApiEnvelope> seasons() => _client.get('/leaderboard/seasons');

  Future<ApiEnvelope> winners(int year) =>
      _client.get('/leaderboard/seasons/$year/winners');
}
