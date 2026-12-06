import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../domain/leaderboard.dart';
import '../../domain/leaderboard_rules.dart';

/// "Vị trí của tôi": the learner's place this season, also when it is far below
/// the loaded rows, and what separates it from a prize place.
class MyPlaceCard extends StatelessWidget {
  const MyPlaceCard({super.key, required this.board});

  final YearlyBoard board;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final me = board.me;
    final needed = dpToPrizePlace(board);
    final inPrizePlaces = me != null && me.position <= prizePlaces;
    return HvpCard(
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('VỊ TRÍ CỦA TÔI', style: t.caption),
          const SizedBox(height: 4),
          if (me == null)
            Text('Bạn chưa có DP trong mùa này', style: t.titleM)
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text('#${me.position}', style: t.displayM),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'trên ${formatInt(board.totalRanked)} học viên',
                    style: t.bodySmall,
                  ),
                ),
                Text('${formatInt(me.dpTotal)} DP', style: t.titleM),
              ],
            ),
          const SizedBox(height: 8),
          if (inPrizePlaces) ...<Widget>[
            const StatusChip(
              label: 'Đang trong Top $prizePlaces',
              tone: ChipTone.success,
            ),
            const SizedBox(height: 6),
            Text(
              'Giữ vị trí đến hết 31/12/${board.year} để nhận thưởng.',
              style: t.bodySmall,
            ),
          ] else if (needed != null)
            Text(
              me == null && needed <= 1
                  ? 'Hoàn thành buổi tập để vào Top $prizePlaces.'
                  : 'Cần thêm ${formatInt(needed)} DP để vào Top $prizePlaces.',
              style: t.body,
            ),
        ],
      ),
    );
  }
}
