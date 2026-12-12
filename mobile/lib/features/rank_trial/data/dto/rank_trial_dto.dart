import '../../../../core/utils/json_utils.dart';
import '../../domain/rank_trial.dart';

RankTrial rankTrialFromJson(JsonMap json) {
  final snapshot = asMap(json['eligibilitySnapshot']);
  return RankTrial(
    id: str(json, 'id'),
    memberName: str(json, 'memberName'),
    targetRankName: str(json, 'targetRankName'),
    targetRankOrder: intOf(json, 'targetRankOrder'),
    status: RankTrialStatus.parse(strOrNull(json, 'status')),
    approverRole: RankTrialApprover.parse(strOrNull(json, 'approverRole')),
    requestedAt: dateOrNull(json, 'requestedAt'),
    currentRankName: strOrNull(snapshot, 'rank'),
    dp: snapshot['dp'] == null ? null : intOf(snapshot, 'dp'),
    monthsInRank:
        snapshot['monthsIn'] == null ? null : doubleOf(snapshot, 'monthsIn'),
    evaluatedAt: dateOrNull(json, 'evaluatedAt'),
    resultNote: strOrNull(json, 'resultNote'),
  );
}

RankTrialRank rankTrialRankFromJson(JsonMap json) => RankTrialRank(
      order: intOf(json, 'rankOrder'),
      name: str(json, 'nameEn'),
      dpThreshold: intOf(json, 'dpThreshold'),
      minActiveMonths: intOf(json, 'minActiveMonths'),
    );
