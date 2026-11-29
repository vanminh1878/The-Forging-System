import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_avatar.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/status_chip.dart';
import 'place_badge.dart';

/// One member on a board or in a list of winners: place, avatar, name and DP.
class MemberRow extends StatelessWidget {
  const MemberRow({
    super.key,
    required this.position,
    required this.fullName,
    required this.dpTotal,
    this.avatarUrl,
    this.subtitle,
    this.isMe = false,
  });

  final int position;
  final String fullName;
  final int dpTotal;
  final String? avatarUrl;

  /// Rank name on the board, prize in a list of winners.
  final String? subtitle;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return HvpCard(
      highlighted: isMe,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: <Widget>[
          PlaceBadge(position: position),
          const SizedBox(width: 10),
          HvpAvatar(url: avatarUrl, name: fullName, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Tooltip(
                  message: fullName,
                  child: Text(
                    fullName,
                    style: t.bodyL,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (subtitle != null) Text(subtitle!, style: t.caption),
                if (isMe) ...<Widget>[
                  const SizedBox(height: 4),
                  const StatusChip(label: 'Bạn', tone: ChipTone.gold),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(formatInt(dpTotal), style: t.titleM),
              Text('DP', style: t.caption),
            ],
          ),
        ],
      ),
    );
  }
}
