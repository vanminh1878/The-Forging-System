import 'package:flutter/material.dart';

import '../../../../core/design/chamfer_border.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../schedule/domain/schedule_dates.dart';

/// Monday..Sunday of a week; every day shows how many sessions it has.
class DayCountStrip extends StatelessWidget {
  const DayCountStrip({
    super.key,
    required this.days,
    required this.counts,
    required this.selected,
    required this.today,
    required this.onSelect,
  });

  final List<DateTime> days;

  /// Sessions per `YYYY-MM-DD`.
  final Map<String, int> counts;
  final DateTime selected;
  final DateTime today;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) => Row(
        children: <Widget>[
          for (final day in days)
            Expanded(
              child: _Day(
                day: day,
                count: counts[isoDay(day)] ?? 0,
                selected: isoDay(day) == isoDay(selected),
                isToday: isoDay(day) == isoDay(today),
                onTap: () => onSelect(day),
              ),
            ),
        ],
      );
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.count,
    required this.selected,
    required this.isToday,
    required this.onTap,
  });

  final DateTime day;
  final int count;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final color = selected ? c.onGold : c.textPrimary;
    const shape = ChamferBorder(cut: 7);
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${weekdayLong(day.weekday)} ${formatDayMonth(day)}, $count buổi${isToday ? ', hôm nay' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: selected ? c.gold : c.surfaceHigh,
          shape: ChamferBorder(
              cut: 7,
              side: BorderSide(color: isToday ? c.gold : c.borderStrong)),
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: HvpLayout.minTap),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(weekdayShort(day.weekday),
                        style: t.caption.copyWith(color: color)),
                    Text('${day.day}', style: t.titleS.copyWith(color: color)),
                    Text(count == 0 ? '–' : '$count buổi',
                        maxLines: 1,
                        style: t.caption.copyWith(color: color, fontSize: 10)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
