import '../../../core/utils/formatters.dart';
import '../domain/dashboard_summary.dart';

/// Only current-period data can be compared with the current membership snapshot.
bool attendanceWarning(DashboardAttendancePoint point,
    {required bool monthly, DateTime? now}) {
  final date = DateTime.tryParse(point.day);
  if (date == null ||
      point.hasPastSessions != true ||
      point.eligibleMembers == null ||
      point.eligibleMembers! <= 0 ||
      point.eligibleAttended == null) {
    return false;
  }
  final today = toVietnamTime(now ?? DateTime.now());
  if (date.year != today.year ||
      date.month != today.month ||
      (!monthly && date.day != today.day)) {
    return false;
  }
  return point.eligibleAttended! * 3 <= point.eligibleMembers!;
}

int attendanceChartCount(DashboardAttendancePoint point,
    {required bool monthly, DateTime? now}) {
  final date = DateTime.tryParse(point.day);
  final today = toVietnamTime(now ?? DateTime.now());
  final current = date != null &&
      date.year == today.year &&
      date.month == today.month &&
      (monthly || date.day == today.day);
  return current &&
          point.eligibleMembers != null &&
          point.eligibleMembers! > 0 &&
          point.eligibleAttended != null
      ? point.eligibleAttended!
      : point.displayedCount;
}
