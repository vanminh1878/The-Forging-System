class DashboardSummary {
  const DashboardSummary(
      {required this.activity,
      required this.weeklyGoal,
      required this.challenges,
      required this.rankDistribution,
      required this.marks,
      required this.retention,
      required this.risks,
      required this.armory});
  final DashboardActivity activity;
  final DashboardWeeklyGoal weeklyGoal;
  final DashboardChallenges challenges;
  final List<DashboardRank> rankDistribution;
  final DashboardMarks marks;
  final DashboardRetention retention;
  final List<DashboardRisk> risks;
  final DashboardArmory armory;
}

class DashboardActivity {
  const DashboardActivity(
      {required this.activeMembers,
      required this.attendedMembers,
      required this.attendanceRate,
      required this.weeklyActiveRate,
      required this.averageSessionsPerMember,
      required this.attendanceSeries});
  final int activeMembers;
  final int attendedMembers;
  final int attendanceRate;
  final int weeklyActiveRate;
  final double averageSessionsPerMember;
  final List<DashboardAttendancePoint> attendanceSeries;
}

class DashboardAttendancePoint {
  const DashboardAttendancePoint({required this.day, required this.count});
  final String day;
  final int count;
}

class DashboardWeeklyGoal {
  const DashboardWeeklyGoal(
      {required this.membersAtGoal,
      required this.hitRate,
      required this.streakRetention});
  final int membersAtGoal;
  final int hitRate;
  final DashboardStreakRetention streakRetention;
}

class DashboardStreakRetention {
  const DashboardStreakRetention(
      {required this.weeks4, required this.weeks8, required this.weeks12});
  final int weeks4;
  final int weeks8;
  final int weeks12;
}

class DashboardChallenges {
  const DashboardChallenges(
      {required this.completed,
      required this.participants,
      required this.completionRate});
  final int completed;
  final int participants;
  final int completionRate;
}

class DashboardRank {
  const DashboardRank(
      {required this.order, required this.name, required this.count});
  final int order;
  final String? name;
  final int count;
}

class DashboardMarks {
  const DashboardMarks(
      {required this.issued,
      required this.redeemed,
      required this.circulating,
      required this.giftCostVnd});
  final int issued;
  final int redeemed;
  final int circulating;
  final int giftCostVnd;
}

class DashboardRetention {
  const DashboardRetention(
      {required this.renewalsCompleted,
      required this.renewalRequests,
      required this.renewalRate,
      required this.comebackMembers});
  final int renewalsCompleted;
  final int renewalRequests;
  final int renewalRate;
  final int comebackMembers;
}

class DashboardRisk {
  const DashboardRisk(
      {required this.memberId, required this.fullName, required this.reasons});
  final String memberId;
  final String fullName;
  final List<String> reasons;
}

class DashboardRedemption {
  const DashboardRedemption(
      {required this.rewardName, required this.status, required this.count});
  final String rewardName;
  final String status;
  final int count;
}

class DashboardArmory {
  const DashboardArmory(
      {required this.pendingRedemptions,
      required this.deliveredRedemptions,
      required this.totalStock,
      required this.outOfStockRewards,
      required this.history});
  final int pendingRedemptions;
  final int deliveredRedemptions;
  final int totalStock;
  final int outOfStockRewards;
  final List<DashboardRedemption> history;
}

abstract interface class AdminDashboardRepository {
  Future<DashboardSummary> summary({required String period, String? branchId});
  Future<List<DashboardRisk>> riskMembers({String? query, String? branchId});
  Future<void> remindRiskMember(String memberId, {String? branchId});
}
