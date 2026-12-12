import '../../../core/network/api_client.dart';
import '../domain/rank_trial.dart';

/// Raw endpoint calls. Returns the unwrapped envelope; mapping to domain
/// entities happens in `dto/`.
class RankTrialApi {
  RankTrialApi(this._api);

  final ApiClient _api;

  Future<ApiEnvelope> openQueue({
    required int page,
    required int limit,
    RankTrialApprover? approver,
  }) =>
      _api.get(
        '/rank-trials',
        query: <String, dynamic>{
          'status': 'OPEN',
          if (approver != null) 'approverRole': approver.wire,
          'page': page,
          'limit': limit,
        },
      );

  Future<ApiEnvelope> detail(String id) =>
      _api.get('/rank-trials/${Uri.encodeComponent(id)}');

  Future<ApiEnvelope> ranks() => _api.get('/ranks');

  Future<ApiEnvelope> decide(
    String id,
    RankTrialDecision decision, {
    String? note,
  }) =>
      _api.post(
        '/rank-trials/${Uri.encodeComponent(id)}/decision',
        body: <String, dynamic>{
          'result': decision.wire,
          if (note != null) 'note': note,
        },
      );
}
