import 'package:hvp_forging/features/schedule/domain/schedule_models.dart';
import 'package:hvp_forging/features/work_log/domain/work_log.dart';

WorkLogEntry sampleEntry(
  String id, {
  String title = 'Boxing tối',
  SessionStatus status = SessionStatus.confirmedPass,
  int? percent = 90,
  int dp = 60,
  int marks = 10,
  String? attitude,
  String? note,
}) =>
    WorkLogEntry(
      attendanceId: id,
      sessionId: 's$id',
      title: title,
      sessionType: SessionType.group,
      date: '2026-03-04',
      // 18:30-19:30 in Vietnam.
      startsAt: DateTime.parse('2026-03-04T11:30:00Z'),
      endsAt: DateTime.parse('2026-03-04T12:30:00Z'),
      branchName: 'The Corner',
      coachName: 'Coach Tuấn',
      lessonPlanTitle: 'Jab và Cross',
      status: status,
      completionPercent: percent,
      dpAwarded: dp,
      marksAwarded: marks,
      attitudeReason: attitude,
      coachNote: note,
    );

class FakeWorkLogRepository implements WorkLogRepository {
  Future<WorkLogPage> Function(WorkLogQuery query)? onFetch;
  final List<WorkLogQuery> calls = <WorkLogQuery>[];

  @override
  Future<WorkLogPage> fetch(WorkLogQuery query) async {
    calls.add(query);
    return onFetch == null
        ? const WorkLogPage(items: <WorkLogEntry>[])
        : onFetch!(query);
  }
}
