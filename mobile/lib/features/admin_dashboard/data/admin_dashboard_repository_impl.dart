import '../../../core/network/api_client.dart';
import '../../../core/utils/json_utils.dart';
import '../domain/dashboard_summary.dart';

class AdminDashboardRepositoryImpl implements AdminDashboardRepository {
  AdminDashboardRepositoryImpl(this._api);
  final ApiClient _api;

  @override
  Future<DashboardSummary> summary(
      {required String period,
      String? branchId,
      String? date,
      String? classId,
      String? chartMonth,
      List<String> branchIds = const []}) async {
    final j = (await _api.get('/admin/dashboard', query: <String, dynamic>{
      'period': period,
      if (date != null) 'date': date,
      if (classId != null) 'classId': classId,
      if (chartMonth != null) 'chartMonth': chartMonth,
      if (branchIds.isNotEmpty) 'branchIds': branchIds.join(','),
      if (branchId != null) 'branchId': branchId
    }))
        .dataMap;
    final activity = asMap(j['activity']);
    final weekly = asMap(j['weeklyGoal']);
    final challenges = asMap(j['challenges']);
    final marks = asMap(j['marks']);
    final retention = asMap(j['retention']);
    final streakGroups = asMap(retention['streakGroups']);
    final withStreak = asMap(streakGroups['withStreak']);
    final withoutStreak = asMap(streakGroups['withoutStreak']);
    final armory = asMap(j['armory']);
    return DashboardSummary(
      activity: DashboardActivity(
          activeMembers: intOf(activity, 'activeMembers'),
          attendedMembers: intOf(activity, 'attendedMembers'),
          attendanceRate: intOf(activity, 'attendanceRate'),
          weeklyActiveRate: intOf(activity, 'weeklyActiveRate'),
          averageSessionsPerMember:
              (activity['averageSessionsPerMember'] as num?)?.toDouble() ?? 0,
          attendanceSeries: asList(activity['attendanceSeries']).map((v) {
            final x = asMap(v);
            return DashboardAttendancePoint(
                day: str(x, 'day'),
                count: intOf(x, 'attendanceCount'),
                uniqueMembers: x['uniqueMembers'] == null
                    ? null
                    : intOf(x, 'uniqueMembers'),
                eligibleMembers: x['eligibleMembers'] == null
                    ? null
                    : intOf(x, 'eligibleMembers'),
                eligibleAttended: x['eligibleAttended'] == null
                    ? null
                    : intOf(x, 'eligibleAttended'),
                hasPastSessions: x['hasPastSessions'] as bool?);
          }).toList(growable: false),
          monthlyAttendanceSeries:
              asList(activity['monthlyAttendanceSeries']).map((v) {
            final x = asMap(v);
            return DashboardAttendancePoint(
                day: str(x, 'day'),
                count: intOf(x, 'attendanceCount'),
                uniqueMembers: x['uniqueMembers'] == null
                    ? null
                    : intOf(x, 'uniqueMembers'),
                eligibleMembers: x['eligibleMembers'] == null
                    ? null
                    : intOf(x, 'eligibleMembers'),
                eligibleAttended: x['eligibleAttended'] == null
                    ? null
                    : intOf(x, 'eligibleAttended'),
                hasPastSessions: x['hasPastSessions'] as bool?);
          }).toList(growable: false)),
      weeklyGoal: DashboardWeeklyGoal(
          membersAtGoal: intOf(weekly, 'membersAtGoal'),
          hitRate: intOf(weekly, 'hitRate'),
          streakRetention: DashboardStreakRetention(
              weeks4: intOf(asMap(weekly['streakRetention']), 'weeks4'),
              weeks8: intOf(asMap(weekly['streakRetention']), 'weeks8'),
              weeks12: intOf(asMap(weekly['streakRetention']), 'weeks12'))),
      challenges: DashboardChallenges(
          completed: intOf(challenges, 'completed'),
          participants: intOf(challenges, 'participants'),
          completionRate: intOf(challenges, 'completionRate')),
      rankDistribution: asList(j['rankDistribution']).map((v) {
        final x = asMap(v);
        return DashboardRank(
            order: intOf(x, 'rankOrder'),
            name: strOrNull(x, 'rankName'),
            count: intOf(x, 'memberCount'));
      }).toList(growable: false),
      marks: DashboardMarks(
          issued: intOf(marks, 'issued'),
          redeemed: intOf(marks, 'redeemed'),
          circulating: intOf(marks, 'circulating'),
          giftCostVnd: strOrNull(marks, 'giftCostVnd'),
          giftCostUnknownCount: intOf(marks, 'giftCostUnknownCount')),
      retention: DashboardRetention(
          renewalsCompleted: intOf(retention, 'renewalsCompleted'),
          renewalRequests: intOf(retention, 'renewalRequests'),
          renewalRate: intOf(retention, 'renewalRate'),
          unknownCompletionCount: intOf(retention, 'unknownCompletionCount'),
          withStreakRate:
              withStreak['rate'] == null ? null : intOf(withStreak, 'rate'),
          withoutStreakRate: withoutStreak['rate'] == null
              ? null
              : intOf(withoutStreak, 'rate'),
          unknownStreakCount: intOf(streakGroups, 'unknown'),
          classUnknownPackages: intOf(retention, 'classUnknownPackages'),
          classes: asList(retention['byClass']).map((v) {
            final item = asMap(v);
            return DashboardRenewalClass(
                id: str(item, 'classId'),
                name: str(item, 'className'),
                total: intOf(item, 'total'),
                renewed: intOf(item, 'renewed'),
                rate: intOf(item, 'rate'));
          }).toList(growable: false),
          comebackMembers: intOf(retention, 'comebackMembers')),
      riskCount: intOf(j, 'riskCount'),
      pendingRenewals: intOf(j, 'pendingRenewals'),
      risks: asList(j['risks']).map((v) {
        final x = asMap(v);
        return DashboardRisk(
            memberId: str(x, 'memberId'),
            fullName: str(x, 'fullName'),
            membershipName: strOrNull(x, 'membershipName'),
            reasons: asList(x['reasons'])
                .map((r) => r.toString())
                .toList(growable: false));
      }).toList(growable: false),
      armory: DashboardArmory(
          pendingRedemptions: intOf(armory, 'pendingRedemptions'),
          deliveredRedemptions: intOf(armory, 'deliveredRedemptions'),
          totalStock: intOf(armory, 'totalStock'),
          outOfStockRewards: intOf(armory, 'outOfStockRewards'),
          history: asList(armory['history']).map((v) {
            final x = asMap(v);
            return DashboardRedemption(
                rewardName: str(x, 'rewardName'),
                status: str(x, 'status'),
                count: intOf(x, 'count'));
          }).toList(growable: false)),
    );
  }

  @override
  Future<DashboardRiskPage> riskMembers(
      {String? query,
      String? branchId,
      int page = 1,
      List<String> branchIds = const []}) async {
    final response =
        await _api.get('/admin/dashboard/risks', query: <String, dynamic>{
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      if (branchId != null) 'branchId': branchId,
      if (branchIds.isNotEmpty) 'branchIds': branchIds.join(','),
      'page': page,
      'limit': 20,
    });
    final meta = PageMeta.fromJson(response.meta);
    final items = response.dataList.map((value) {
      final x = asMap(value);
      return DashboardRisk(
        memberId: str(x, 'memberId'),
        fullName: str(x, 'fullName'),
        membershipName: strOrNull(x, 'membershipName'),
        reasons: asList(x['reasons'])
            .map((reason) => reason.toString())
            .toList(growable: false),
      );
    }).toList(growable: false);
    return DashboardRiskPage(
        items: items,
        page: meta.page,
        totalPages: meta.totalPages,
        total: meta.total);
  }

  @override
  Future<void> remindRiskMember(String memberId,
          {String? branchId, List<String> branchIds = const []}) =>
      _api.post('/admin/dashboard/risks/$memberId/remind',
          query: <String, dynamic>{
            if (branchId != null) 'branchId': branchId,
            if (branchIds.isNotEmpty) 'branchIds': branchIds.join(',')
          });
}
