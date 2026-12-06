import '../../../core/network/api_client.dart';
import '../../../core/utils/json_utils.dart';
import '../../schedule/domain/schedule_dates.dart';
import '../../schedule/domain/schedule_models.dart'
    show SessionStatus, SessionType;
import '../domain/work_log.dart';

final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

WorkLogEntry workLogEntryFromJson(JsonMap j) {
  final session = asMap(j['session']);
  return WorkLogEntry(
    attendanceId: str(j, 'attendanceId'),
    sessionId: str(session, 'id'),
    title: strOrNull(session, 'title'),
    sessionType: SessionType.parse(strOrNull(session, 'sessionType')),
    isExam: boolOf(session, 'isExam'),
    date: str(session, 'date'),
    startsAt: dateOrNull(session, 'startsAt') ?? _epoch,
    endsAt: dateOrNull(session, 'endsAt') ?? _epoch,
    branchName: str(asMap(session['branch']), 'name'),
    coachName: strOrNull(asMap(session['coach']), 'fullName'),
    lessonPlanTitle: strOrNull(asMap(session['lessonPlan']), 'title'),
    status: SessionStatus.parse(strOrNull(j, 'status')),
    checkinAt: dateOrNull(j, 'checkinAt'),
    completionPercent:
        j['completionPercent'] == null ? null : intOf(j, 'completionPercent'),
    dpAwarded: intOf(j, 'dpAwarded'),
    marksAwarded: intOf(j, 'marksAwarded'),
    attitudeReason: strOrNull(j, 'attitudeReason'),
    coachNote: strOrNull(j, 'coachNote'),
  );
}

class WorkLogRepositoryImpl implements WorkLogRepository {
  WorkLogRepositoryImpl(this._api);

  final ApiClient _api;

  @override
  Future<WorkLogPage> fetch(WorkLogQuery query) async {
    final status = query.status.status;
    final from = query.from;
    final to = query.to;
    final envelope = await _api.get('/me/work-log', query: <String, dynamic>{
      'page': query.page,
      if (status != null) 'status': status.wire,
      if (from != null) 'from': isoDay(from),
      if (to != null) 'to': isoDay(to),
    });
    final meta = asMap(envelope.meta);
    final totals = asMap(meta['totals']);
    return WorkLogPage(
      items: envelope.dataList
          .map((x) => workLogEntryFromJson(asMap(x)))
          .toList(growable: false),
      page: intOf(meta, 'page', 1),
      totalPages: intOf(meta, 'totalPages', 1),
      total: intOf(meta, 'total'),
      passed: intOf(totals, 'passed'),
      dp: intOf(totals, 'dp'),
      marks: intOf(totals, 'marks'),
    );
  }
}
