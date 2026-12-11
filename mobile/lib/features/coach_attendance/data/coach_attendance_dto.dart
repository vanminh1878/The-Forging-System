import '../../../core/network/api_client.dart';
import '../../../core/utils/json_utils.dart';
import '../../schedule/domain/schedule_models.dart'
    show SessionStatus, SessionType;
import '../domain/academy.dart';
import '../domain/coach_session.dart';
import '../domain/history.dart';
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
      academyResult: AcademyResult.parse(strOrNull(j, 'academyResult')),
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

/// Body of an Academy result; a null note is left out so the stored one stays.
JsonMap academyInputToJson(AcademyInput input) => <String, dynamic>{
      'passed': input.passed,
      if (input.note != null) 'note': input.note,
    };

JsonMap academyEntriesToJson(List<AcademyEntry> entries) => <String, dynamic>{
      'results': <Map<String, dynamic>>[
        for (final e in entries)
          <String, dynamic>{
            'memberId': e.memberId,
            'passed': e.passed,
            if (e.note != null) 'note': e.note,
          },
      ],
    };

List<String> _warnings(JsonMap j) => asList(j['warnings'])
    .map((w) => str(asMap(w), 'message'))
    .where((m) => m.isNotEmpty)
    .toList(growable: false);

AcademyOutcome academyOutcomeFromJson(JsonMap j) => AcademyOutcome(
      memberId: str(j, 'memberId'),
      result: AcademyResult.parse(strOrNull(j, 'academyResult')) ??
          AcademyResult.fail,
      note: strOrNull(j, 'academyNote'),
      dpAwarded: intOf(j, 'dpAwarded'),
      marksAwarded: intOf(j, 'marksAwarded'),
      academyDp: intOf(j, 'academyDp'),
      academyMarks: intOf(j, 'academyMarks'),
      warnings: _warnings(j),
    );

AcademyBulkOutcome academyBulkFromJson(JsonMap j) => AcademyBulkOutcome(
      asList(j['results']).map((x) {
        final item = asMap(x);
        final result = item['result'];
        return AcademyBulkItem(
          memberId: str(item, 'memberId'),
          outcome:
              result == null ? null : academyOutcomeFromJson(asMap(result)),
          error: strOrNull(asMap(item['error']), 'message'),
        );
      }).toList(growable: false),
    );

QuotaPart _quotaPart(JsonMap j) => QuotaPart(
      limit: intOf(j, 'limit'),
      used: intOf(j, 'used'),
      remaining: intOf(j, 'remaining'),
    );

AttitudeQuota attitudeQuotaFromJson(JsonMap j) => AttitudeQuota(
      date: str(j, 'date'),
      day: _quotaPart(asMap(j['day'])),
      month: _quotaPart(asMap(j['month'])),
    );

HistoryEntry historyEntryFromJson(JsonMap j) {
  final session = asMap(j['session']);
  final member = asMap(j['member']);
  return HistoryEntry(
    attendanceId: str(j, 'attendanceId'),
    sessionId: str(session, 'id'),
    sessionTitle: strOrNull(session, 'title'),
    startsAt: dateOrNull(session, 'startsAt') ?? _epoch,
    memberName: str(member, 'fullName'),
    avatarUrl: strOrNull(member, 'avatarUrl'),
    status: SessionStatus.parse(strOrNull(j, 'status')),
    completionPercent:
        j['completionPercent'] == null ? null : intOf(j, 'completionPercent'),
    dpAwarded: intOf(j, 'dpAwarded'),
    marksAwarded: intOf(j, 'marksAwarded'),
    attitudeReason: strOrNull(j, 'attitudeReason'),
    coachNote: strOrNull(j, 'coachNote'),
    confirmedAt: dateOrNull(j, 'confirmedAt') ?? _epoch,
  );
}

HistoryPage historyPageFromEnvelope(ApiEnvelope e) {
  final meta = asMap(e.meta);
  final totals = asMap(meta['totals']);
  return HistoryPage(
    items: e.dataList
        .map((x) => historyEntryFromJson(asMap(x)))
        .toList(growable: false),
    page: intOf(meta, 'page', 1),
    totalPages: intOf(meta, 'totalPages', 1),
    total: intOf(meta, 'total'),
    passed: intOf(totals, 'passed'),
    dp: intOf(totals, 'dp'),
    attitude: intOf(totals, 'attitude'),
  );
}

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
