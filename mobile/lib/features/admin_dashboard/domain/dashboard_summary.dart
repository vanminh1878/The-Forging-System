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
      required this.attendanceSeries});
  final int activeMembers;
  final int attendedMembers;
  final int attendanceRate;
  final int weeklyActiveRate;
  final List<DashboardAttendancePoint> attendanceSeries;
}

class DashboardAttendancePoint {
  const DashboardAttendancePoint({required this.day, required this.count});
  final String day;
  final int count;
}

class DashboardWeeklyGoal {
  const DashboardWeeklyGoal(
      {required this.membersAtGoal, required this.hitRate});
  final int membersAtGoal;
  final int hitRate;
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
      required this.circulating});
  final int issued;
  final int redeemed;
  final int circulating;
}

class DashboardRetention {
  const DashboardRetention(
      {required this.renewalsCompleted,
      required this.renewalRequests,
      required this.comebackMembers});
  final int renewalsCompleted;
  final int renewalRequests;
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
      required this.history});
  final int pendingRedemptions;
  final int deliveredRedemptions;
  final List<DashboardRedemption> history;
}

abstract interface class AdminDashboardRepository {
  Future<DashboardSummary> summary({required String period, String? branchId});
  Future<List<DashboardRisk>> riskMembers({String? query, String? branchId});
  Future<void> remindRiskMember(String memberId, {String? branchId});
}
