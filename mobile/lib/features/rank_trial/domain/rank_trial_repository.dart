import 'rank_trial.dart';

/// Examiner side of the Rank Trial. Every call throws `ApiException`.
abstract class RankTrialRepository {
  /// Open requests the signed-in role may see, longest waiting first.
  /// [approver] narrows the list on the server so pages and totals stay correct.
  Future<RankTrialPage> openQueue({RankTrialApprover? approver, int page = 1});

  Future<RankTrial> detail(String id);

  /// The rank ladder, for the requirement shown next to a learner's numbers.
  Future<List<RankTrialRank>> ladder();

  /// Throws with code `TRIAL_ALREADY_DECIDED` or `GATES_NOT_MET` when the
  /// request can no longer be decided this way.
  Future<void> decide(String id, RankTrialDecision decision, {String? note});
}
