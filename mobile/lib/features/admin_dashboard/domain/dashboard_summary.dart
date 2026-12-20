class DashboardSummary {
  const DashboardSummary(
      {required this.activity,
      required this.weeklyGoal,
      required this.challenges,
      required this.rankDistribution,
      required this.marks,
      required this.retention,
      required this.riskCount,
      this.pendingRenewals = 0,
      required this.risks,
      required this.armory});
  final DashboardActivity activity;
  final DashboardWeeklyGoal weeklyGoal;
  final DashboardChallenges challenges;
  final List<DashboardRank> rankDistribution;
  final DashboardMarks marks;
  final DashboardRetention retention;
  final int riskCount;
  final int pendingRenewals;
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
      required this.attendanceSeries,
      this.monthlyAttendanceSeries = const <DashboardAttendancePoint>[]});
  final int activeMembers;
  final int attendedMembers;
  final int attendanceRate;
  final int weeklyActiveRate;
  final double averageSessionsPerMember;
  final List<DashboardAttendancePoint> attendanceSeries;
  final List<DashboardAttendancePoint> monthlyAttendanceSeries;
}

class DashboardAttendancePoint {
  const DashboardAttendancePoint(
      {required this.day,
      required this.count,
      this.uniqueMembers,
      this.eligibleMembers,
      this.eligibleAttended,
      this.hasPastSessions});
  final String day;
  final int count;
  final int? uniqueMembers;
  final int? eligibleMembers;
  final int? eligibleAttended;
  final bool? hasPastSessions;

  int get displayedCount => uniqueMembers ?? count;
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
      required this.giftCostVnd,
      this.giftCostUnknownCount = 0});
  final int issued;
  final int redeemed;
  final int circulating;
  final String? giftCostVnd;
  final int giftCostUnknownCount;
}

class DashboardRetention {
  const DashboardRetention(
      {required this.renewalsCompleted,
      required this.renewalRequests,
      required this.renewalRate,
      required this.comebackMembers,
      this.unknownCompletionCount = 0,
      this.withStreakRate,
      this.withoutStreakRate,
      this.unknownStreakCount = 0,
      this.classes = const [],
      this.classUnknownPackages = 0});
  final int renewalsCompleted;
  final int renewalRequests;
  final int renewalRate;
  final int comebackMembers;
  final int unknownCompletionCount;
  final int? withStreakRate;
  final int? withoutStreakRate;
  final int unknownStreakCount;
  final List<DashboardRenewalClass> classes;
  final int classUnknownPackages;
}

class DashboardRenewalClass {
  const DashboardRenewalClass(
      {required this.id,
      required this.name,
      required this.total,
      required this.renewed,
      required this.rate});
  final String id;
  final String name;
  final int total;
  final int renewed;
  final int rate;
}

class DashboardRisk {
  const DashboardRisk(
      {required this.memberId,
      required this.fullName,
      required this.reasons,
      this.membershipName});
  final String memberId;
  final String fullName;
  final List<String> reasons;
  final String? membershipName;
}

class DashboardRiskPage {
  const DashboardRiskPage(
      {required this.items,
      required this.page,
      required this.totalPages,
      required this.total});
  final List<DashboardRisk> items;
  final int page;
  final int totalPages;
  final int total;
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
  Future<DashboardSummary> summary(
      {required String period,
      String? branchId,
      String? date,
      String? classId,
      String? chartMonth,
      List<String> branchIds = const []});
  Future<DashboardRiskPage> riskMembers(
      {String? query,
      String? branchId,
      int page = 1,
      List<String> branchIds = const []});
  Future<void> remindRiskMember(String memberId,
      {String? branchId, List<String> branchIds = const []});
}
