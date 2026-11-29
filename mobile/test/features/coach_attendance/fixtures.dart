import 'package:hvp_forging/features/coach_attendance/domain/coach_attendance_repository.dart';
import 'package:hvp_forging/features/coach_attendance/domain/coach_session.dart';
import 'package:hvp_forging/features/schedule/domain/schedule_models.dart';

/// Wednesday 04/03/2026.
final DateTime coachToday = DateTime.utc(2026, 3, 4);

CoachSession sampleSession(
  String id, {
  String title = 'Boxing tối',
  String date = '2026-03-04',
  int registered = 12,
  int checkedIn = 9,
  int reviewed = 3,
  bool cancelled = false,
  bool exam = false,
  String? lesson = 'Jab và Cross',
}) =>
    CoachSession(
      sessionId: id,
      title: title,
      sessionType: SessionType.group,
      isExam: exam,
      isCancelled: cancelled,
      // 18:30-19:30 in Vietnam.
      startsAt: DateTime.parse('${date}T11:30:00Z'),
      endsAt: DateTime.parse('${date}T12:30:00Z'),
      date: date,
      branchName: 'The Corner',
      lessonPlanTitle: lesson,
      registered: registered,
      checkedIn: checkedIn,
      reviewed: reviewed,
    );

class FakeCoachAttendanceRepository implements CoachAttendanceRepository {
  Future<List<CoachSession>> Function(DateTime day)? onDay;
  Future<List<CoachSession>> Function(DateTime day)? onWeek;
  final List<DateTime> days = <DateTime>[];
  final List<DateTime> weeks = <DateTime>[];

  @override
  Future<List<CoachSession>> sessionsOfWeek(DateTime day) async {
    weeks.add(day);
    return onWeek == null ? <CoachSession>[] : onWeek!(day);
  }

  @override
  Future<List<CoachSession>> sessionsOfDay(DateTime day) async {
    days.add(day);
    return onDay == null ? <CoachSession>[] : onDay!(day);
  }
}
