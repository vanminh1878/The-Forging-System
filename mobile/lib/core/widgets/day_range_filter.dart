import 'package:flutter/material.dart';

import '../design/hvp_icons.dart';
import '../utils/formatters.dart';
import 'hvp_button.dart';

/// "Từ ngày / Đến ngày" filter of a history list. Days are date-only UTC values;
/// the picker offers both the calendar and typed input.
class DayRangeFilter extends StatelessWidget {
  const DayRangeFilter({
    super.key,
    required this.from,
    required this.to,
    required this.lastDay,
    required this.onChanged,
    this.fromHelp = 'Từ ngày',
    this.toHelp = 'Đến ngày',
  });

  final DateTime? from;
  final DateTime? to;

  /// The newest day that can be picked (today).
  final DateTime lastDay;
  final void Function(DateTime? from, DateTime? to) onChanged;
  final String fromHelp;
  final String toHelp;

  static final DateTime _firstDay = DateTime(2025);

  static String _label(DateTime day) => formatCalendarDate(toIsoDate(day));

  /// Picking one end past the other moves the other with it, so the range is
  /// never reversed.
  Future<void> _pick(BuildContext context, {required bool isFrom}) async {
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: local((isFrom ? from : to) ?? lastDay),
      firstDate: _firstDay,
      lastDate: local(lastDay),
      helpText: isFrom ? fromHelp : toHelp,
    );
    if (picked == null) return;
    final day = DateTime.utc(picked.year, picked.month, picked.day);
    var start = isFrom ? day : from;
    var end = isFrom ? to : day;
    if (start != null && end != null && start.isAfter(end)) {
      start = day;
      end = day;
    }
    onChanged(start, end);
  }

  @override
  Widget build(BuildContext context) {
    final start = from;
    final end = to;
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: HvpButton.secondary(
                label: start == null ? 'Từ ngày' : _label(start),
                icon: HvpIcons.eventStart,
                small: true,
                expand: true,
                onPressed: () => _pick(context, isFrom: true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: HvpButton.secondary(
                label: end == null ? 'Đến ngày' : _label(end),
                icon: HvpIcons.eventEnd,
                small: true,
                expand: true,
                onPressed: () => _pick(context, isFrom: false),
              ),
            ),
          ],
        ),
        if (start != null || end != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => onChanged(null, null),
              icon: const Icon(HvpIcons.close, size: 18),
              label: const Text('Bỏ lọc ngày'),
            ),
          ),
      ],
    );
  }
}
