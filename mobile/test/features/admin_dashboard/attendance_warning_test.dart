import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/features/admin_dashboard/domain/dashboard_summary.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/attendance_warning.dart';

void main() {
  final now = DateTime.utc(2026, 12, 20, 6);
  DashboardAttendancePoint point(String day, int? total, int? attended,
          {bool hasSession = true}) =>
      DashboardAttendancePoint(
          day: day,
          count: 10,
          uniqueMembers: 8,
          eligibleMembers: total,
          eligibleAttended: attended,
          hasPastSessions: hasSession);

  test('warns at or below one third for the current period only', () {
    expect(
        attendanceWarning(point('2026-12-20', 30, 10),
            monthly: false, now: now),
        isTrue);
    expect(
        attendanceWarning(point('2026-12-20', 30, 11),
            monthly: false, now: now),
        isFalse);
    expect(
        attendanceWarning(point('2026-12-19', 30, 1), monthly: false, now: now),
        isFalse);
    expect(
        attendanceWarning(point('2026-12-01', 30, 10), monthly: true, now: now),
        isTrue);
    expect(
        attendanceWarning(point('2026-11-01', 30, 1), monthly: true, now: now),
        isFalse);
  });

  test('does not warn with missing denominator or without sessions', () {
    expect(
        attendanceWarning(point('2026-12-20', 0, 0), monthly: false, now: now),
        isFalse);
    expect(
        attendanceWarning(point('2026-12-20', null, null),
            monthly: false, now: now),
        isFalse);
    expect(
        attendanceWarning(point('2026-12-20', 30, 0, hasSession: false),
            monthly: false, now: now),
        isFalse);
    expect(
        attendanceWarning(
            const DashboardAttendancePoint(day: '2026-12-20', count: 0),
            monthly: false,
            now: now),
        isFalse);
  });

  test('current chart counts match the current eligible cohort', () {
    expect(
        attendanceChartCount(point('2026-12-20', 30, 3),
            monthly: false, now: now),
        3);
    expect(
        attendanceChartCount(point('2026-12-19', 30, 3),
            monthly: false, now: now),
        8);
  });
}
