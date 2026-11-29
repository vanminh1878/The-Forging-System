import '../../../core/utils/json_utils.dart';
import '../../schedule/domain/schedule_models.dart' show SessionType;
import '../domain/coach_session.dart';

final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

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
