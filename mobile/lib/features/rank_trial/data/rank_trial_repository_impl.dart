import '../../../core/network/api_client.dart';
import '../../../core/utils/json_utils.dart';
import '../domain/rank_trial.dart';
import '../domain/rank_trial_repository.dart';
import 'dto/rank_trial_dto.dart';
import 'rank_trial_api.dart';

class RankTrialRepositoryImpl implements RankTrialRepository {
  RankTrialRepositoryImpl(this._api);

  final RankTrialApi _api;

  static const int pageSize = 20;

  @override
  Future<RankTrialPage> openQueue({
    RankTrialApprover? approver,
    int page = 1,
  }) async {
    final response = await _api.openQueue(
      page: page,
      limit: pageSize,
      approver: approver,
    );
    final meta = PageMeta.fromJson(response.meta, fallbackLimit: pageSize);
    return RankTrialPage(
      items: response.dataList
          .map((entry) => rankTrialFromJson(asMap(entry)))
          .toList(growable: false),
      page: meta.page,
      totalPages: meta.totalPages,
      total: meta.total,
    );
  }

  @override
  Future<RankTrial> detail(String id) async =>
      rankTrialFromJson((await _api.detail(id)).dataMap);

  @override
  Future<void> decide(
    String id,
    RankTrialDecision decision, {
    String? note,
  }) async {
    await _api.decide(id, decision, note: normalizeRankTrialNote(note));
  }
}
