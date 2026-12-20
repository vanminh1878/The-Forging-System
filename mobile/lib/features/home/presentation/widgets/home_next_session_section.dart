import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../domain/home_summary.dart';
import 'home_card.dart';

class HomeNextSessionSection extends StatelessWidget {
  const HomeNextSessionSection({super.key, required this.session});
  final HomeSession? session;
  @override
  Widget build(BuildContext context) {
    final next = session;
    final date = next == null ? null : toVietnamTime(next.startsAt);
    final now = toVietnamTime(DateTime.now());
    final isToday = date != null &&
        date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
    final dayLabel = date == null
        ? ''
        : const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'][date.weekday - 1];
    final timeLabel = next == null
        ? ''
        : '${formatTime(next.startsAt)}${next.endsAt == null ? '' : '–${formatTime(next.endsAt!)}'}';
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(children: [
            Expanded(
                child: Semantics(
                    header: true,
                    child: Text('Buổi tập tiếp theo',
                        style: context.txt.titleS
                            .copyWith(fontWeight: FontWeight.w700)))),
            TextButton(
                style: TextButton.styleFrom(
                    foregroundColor: context.hvp.gold,
                    padding: EdgeInsets.zero),
                onPressed: () => context.go(StudentPaths.schedule),
                child: const Text('Xem lịch →')),
          ]),
          const SizedBox(height: 8),
          if (next == null)
            const EmptyState(
                icon: HvpIcons.calendar,
                title: 'Chưa có buổi tập sắp tới',
                message: 'Xem lịch tập để cập nhật các buổi mới.')
          else
            HomeCard(
                onTap: () => next.id == null || next.id!.isEmpty
                    ? context.go(StudentPaths.schedule)
                    : context.push(StudentPaths.session(next.id!)),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                          width: 44,
                          child: Column(children: [
                            Text('${date!.day}',
                                style: context.txt.titleL
                                    .copyWith(fontStyle: FontStyle.normal)),
                            Text('Th${date.month}',
                                style: context.txt.bodySmall),
                          ])),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(next.title ?? 'Buổi tập',
                                style: context.txt.body
                                    .copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text('$dayLabel · $timeLabel',
                                style: context.txt.bodySmall),
                            Text(next.coachName, style: context.txt.bodySmall),
                          ])),
                      const SizedBox(width: 8),
                      Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                  color: context.hvp.goldSoft,
                                  borderRadius: BorderRadius.circular(20),
                                  border:
                                      Border.all(color: context.hvp.border)),
                              child: Text(isToday ? 'HÔM NAY' : 'SẮP TỚI',
                                  style: context.txt.caption),
                            ),
                            const SizedBox(height: 6),
                            Text(
                                next.id == null || next.id!.isEmpty
                                    ? 'Xem lịch ›'
                                    : 'Xem nội dung ›',
                                style: context.txt.bodySmall.copyWith(
                                    color: context.hvp.gold,
                                    fontWeight: FontWeight.w700)),
                          ]),
                    ])),
        ]);
  }
}
