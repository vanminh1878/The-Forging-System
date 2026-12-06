import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../leaderboard/domain/season_results.dart';
import '../../../leaderboard/presentation/widgets/place_badge.dart';
import '../../domain/leaderboard_admin.dart';

/// One winner with contact details, the prize and its handover.
class WinnerCard extends StatelessWidget {
  const WinnerCard({super.key, required this.winner, required this.onAward});

  final AdminWinner winner;
  final VoidCallback onAward;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final (String label, ChipTone tone) = switch (winner.status) {
      PrizeStatus.pending => ('Chờ trao', ChipTone.warning),
      PrizeStatus.awarded => ('Đã trao', ChipTone.success),
      PrizeStatus.cancelled => ('Đã hủy', ChipTone.danger),
    };
    return HvpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              PlaceBadge(position: winner.position),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      winner.fullName,
                      style: t.bodyL,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (winner.phone != null)
                      IconLabel(icon: HvpIcons.phone, label: winner.phone!),
                    Text('${formatInt(winner.dpTotal)} DP', style: t.caption),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(label: label, tone: tone),
            ],
          ),
          const SizedBox(height: 8),
          IconLabel(
            icon: HvpIcons.gift,
            label: winner.prize ?? 'Chưa có phần thưởng',
            style: t.body,
          ),
          if (winner.status == PrizeStatus.awarded) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              <String>[
                'Trao bởi ${winner.awardedByName ?? 'hệ thống'}',
                if (winner.awardedAt != null) formatDateTime(winner.awardedAt!),
              ].join(' · '),
              style: t.caption,
            ),
            if (winner.note != null) Text(winner.note!, style: t.bodySmall),
          ],
          if (winner.status == PrizeStatus.pending) ...<Widget>[
            const SizedBox(height: 10),
            HvpButton.primary(
              label: 'Đánh dấu đã trao',
              icon: HvpIcons.checkCircle,
              small: true,
              expand: true,
              onPressed: onAward,
            ),
          ],
        ],
      ),
    );
  }
}
