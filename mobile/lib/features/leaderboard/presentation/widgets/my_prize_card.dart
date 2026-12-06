import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../domain/season_results.dart';

/// Shown to a winner: the place they finished on, the prize and whether it was
/// handed over.
class MyPrizeCard extends StatelessWidget {
  const MyPrizeCard({super.key, required this.prize});

  final MyPrize prize;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final (String label, ChipTone tone) = switch (prize.status) {
      PrizeStatus.pending => ('Chờ trao', ChipTone.warning),
      PrizeStatus.awarded => ('Đã trao', ChipTone.success),
      PrizeStatus.cancelled => ('Đã hủy', ChipTone.danger),
    };
    return HvpCard(
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('KẾT QUẢ CỦA TÔI', style: t.caption),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text('#${prize.position}', style: t.displayM),
              const Spacer(),
              Text('${formatInt(prize.dpTotal)} DP', style: t.titleM),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Phần thưởng: ${prize.prize ?? 'sẽ được thông báo sau'}',
            style: t.body,
          ),
          const SizedBox(height: 8),
          StatusChip(label: label, tone: tone),
        ],
      ),
    );
  }
}
