import '../../../core/utils/json_utils.dart';
import '../../schedule/domain/schedule_models.dart'
    show SessionStatus, SessionType;
import '../domain/coach_session.dart';
import '../domain/review.dart';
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

/// Body of a verdict; absent fields are left out, not sent as null.
JsonMap reviewInputToJson(ReviewInput input) => <String, dynamic>{
      'present': input.present,
      if (input.completionPercent != null)
        'completionPercent': input.completionPercent,
      if (input.attitudeReason != null) ...<String, dynamic>{
        'attitude': true,
        'attitudeReason': input.attitudeReason,
      },
      if (input.note != null) 'note': input.note,
    };

ReviewOutcome reviewOutcomeFromJson(JsonMap j) => ReviewOutcome(
      memberId: str(j, 'memberId'),
      status: SessionStatus.parse(strOrNull(j, 'status')),
      dpAwarded: intOf(j, 'dpAwarded'),
      marksAwarded: intOf(j, 'marksAwarded'),
      attitudeGranted: boolOf(j, 'attitudeGranted'),
      sessionRefunded: boolOf(j, 'sessionRefunded'),
      warnings: asList(j['warnings'])
          .map((w) => str(asMap(w), 'message'))
          .where((m) => m.isNotEmpty)
          .toList(growable: false),
    );

BulkOutcome bulkOutcomeFromJson(JsonMap j) => BulkOutcome(
      asList(j['results']).map((x) {
        final item = asMap(x);
        final review = item['review'];
        return BulkItem(
          memberId: str(item, 'memberId'),
          outcome: review == null ? null : reviewOutcomeFromJson(asMap(review)),
          error: strOrNull(asMap(item['error']), 'message'),
        );
      }).toList(growable: false),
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
