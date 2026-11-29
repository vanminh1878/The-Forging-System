import '../../../core/utils/json_utils.dart';
import '../../schedule/domain/schedule_models.dart'
    show SessionStatus, SessionType;
import '../domain/coach_session.dart';
import '../domain/roster_member.dart';

final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

RosterMember rosterMemberFromJson(JsonMap j) => RosterMember(
      memberId: str(j, 'memberId'),
      memberCode: str(j, 'memberCode'),
      fullName: str(j, 'fullName'),
      avatarUrl: strOrNull(j, 'avatarUrl'),
      rankName: strOrNull(asMap(j['rank']), 'name'),
      otherBranch: boolOf(j, 'otherBranch'),
      status: SessionStatus.parse(strOrNull(j, 'status')),
      checkinAt: dateOrNull(j, 'checkinAt'),
      completionPercent:
          j['completionPercent'] == null ? null : intOf(j, 'completionPercent'),
      dpAwarded: intOf(j, 'dpAwarded'),
      coachNote: strOrNull(j, 'coachNote'),
    );

CoachSession coachSessionFromJson(JsonMap j) {
  final counts = asMap(j['counts']);
  return CoachSession(
    sessionId: str(j, 'sessionId'),
    className: strOrNull(j, 'className'),
    title: strOrNull(j, 'title'),
    sessionType: SessionType.parse(strOrNull(j, 'sessionType')),
    isExam: boolOf(j, 'isExam'),
    isCancelled: strOrNull(j, 'status') == 'CANCELLED',
    startsAt: dateOrNull(j, 'startsAt') ?? _epoch,
    endsAt: dateOrNull(j, 'endsAt') ?? _epoch,
    date: str(j, 'date'),
    branchName: str(asMap(j['branch']), 'name'),
    lessonPlanTitle: strOrNull(asMap(j['lessonPlan']), 'title'),
    registered: intOf(counts, 'registered'),
    checkedIn: intOf(counts, 'checkedIn'),
    reviewed: intOf(counts, 'reviewed'),
  );
}
