class HomeSummary {
  const HomeSummary(
      {required this.fullName,
      required this.dpBalance,
      required this.marksBalance,
      required this.rankName,
      required this.rankOrder,
      required this.nextRankThreshold,
      required this.streakWeeks,
      required this.nextSession,
      required this.openChallenges});
  final String fullName;
  final int dpBalance;
  final int marksBalance;
  final String? rankName;
  final int? rankOrder;
  final int? nextRankThreshold;
  final int streakWeeks;
  final HomeSession? nextSession;
  final List<HomeChallenge> openChallenges;
}

class HomeSession {
  const HomeSession(
      {required this.title,
      this.id,
      this.endsAt,
      required this.startsAt,
      required this.branchName,
      required this.coachName});
  final String? title;
  final String? id;
  final DateTime startsAt;
  final DateTime? endsAt;
  final String branchName;
  final String coachName;
}

class HomeChallenge {
  const HomeChallenge(
      {required this.title,
      this.description,
      required this.target,
      required this.progressValue,
      required this.rewardDp,
      required this.rewardMarks,
      required this.endsAt});
  final String title;
  final String? description;
  final int target;
  final int? progressValue;
  final int rewardDp;
  final int rewardMarks;
  final DateTime endsAt;
}

abstract interface class HomeRepository {
  Future<HomeSummary> summary();
}
