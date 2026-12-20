import '../../../core/network/api_client.dart';
import '../../../core/utils/json_utils.dart';
import '../domain/home_summary.dart';

class HomeRepositoryImpl implements HomeRepository {
  HomeRepositoryImpl(this._api);
  final ApiClient _api;

  @override
  Future<HomeSummary> summary() async {
    final json = (await _api.get('/me/home')).dataMap;
    final session = asMap(json['nextSession']);
    final challenges = asList(json['openChallenges']).map((value) {
      final challenge = asMap(value);
      return HomeChallenge(
        title: str(challenge, 'title'),
        description: strOrNull(challenge, 'description'),
        target: intOf(challenge, 'target'),
        progressValue: challenge['progressValue'] == null
            ? null
            : intOf(challenge, 'progressValue'),
        rewardDp: intOf(challenge, 'rewardDp'),
        rewardMarks: intOf(challenge, 'rewardMarks'),
        endsAt: dateOrNull(challenge, 'endsAt')!,
      );
    }).toList(growable: false);
    return HomeSummary(
      fullName: str(json, 'fullName'),
      dpBalance: intOf(json, 'dpBalance'),
      marksBalance: intOf(json, 'marksBalance'),
      rankName: strOrNull(json, 'rankName'),
      rankOrder: json['rankOrder'] == null ? null : intOf(json, 'rankOrder'),
      nextRankThreshold: json['nextRankThreshold'] == null
          ? null
          : intOf(json, 'nextRankThreshold'),
      streakWeeks: intOf(json, 'currentStreakWeeks'),
      nextSession: session.isEmpty
          ? null
          : HomeSession(
              id: strOrNull(session, 'id'),
              title: strOrNull(session, 'title'),
              startsAt: dateOrNull(session, 'startsAt')!,
              endsAt: dateOrNull(session, 'endsAt'),
              branchName: str(session, 'branchName'),
              coachName: str(session, 'coachName')),
      openChallenges: challenges,
    );
  }
}
