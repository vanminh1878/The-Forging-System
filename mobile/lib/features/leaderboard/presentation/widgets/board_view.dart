import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../domain/leaderboard.dart';
import '../../domain/leaderboard_rules.dart';
import '../providers/leaderboard_providers.dart';
import 'current_prizes.dart';
import 'member_row.dart';
import 'my_place_card.dart';

/// The board of the season in progress.
class BoardView extends ConsumerWidget {
  const BoardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncBody<YearlyBoard?>(
      value: ref.watch(currentBoardProvider),
      onRetry: () => ref.invalidate(currentBoardProvider),
      builder: (context, board) => HvpRefresh(
        onRefresh: () {
          ref.invalidate(seasonsProvider);
          return ref.refresh(currentBoardProvider.future);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: board == null ? _noSeason(ref) : _rows(context, board),
        ),
      ),
    );
  }

  List<Widget> _noSeason(WidgetRef ref) => <Widget>[
        EmptyState(
          icon: HvpIcons.trophyBold,
          title: 'Chưa có mùa giải',
          message: 'Mùa giải năm nay chưa được mở.',
          actionLabel: 'Tải lại',
          onAction: () => ref.invalidate(currentBoardProvider),
        ),
      ];

  List<Widget> _rows(BuildContext context, YearlyBoard board) {
    final winners = board.items.where((e) => e.position <= prizePlaces);
    final chasing = board.items.where((e) => e.position > prizePlaces);
    return <Widget>[
      _SeasonHeader(board: board),
      const SizedBox(height: 12),
      if (board.items.isNotEmpty) ...<Widget>[
        MyPlaceCard(board: board),
        const SizedBox(height: 12),
      ],
      CurrentPrizes(year: board.year),
      const SizedBox(height: 16),
      if (board.items.isEmpty)
        EmptyState(
          icon: HvpIcons.trophyBold,
          title: 'Chưa ai có DP',
          message: 'Hoàn thành buổi tập để mở màn bảng xếp hạng mùa này.',
          actionLabel: 'Xem lịch tập',
          onAction: () => context.go(StudentPaths.schedule),
        ),
      if (winners.isNotEmpty) ..._section(context, 'Top $prizePlaces', winners),
      if (chasing.isNotEmpty) ...<Widget>[
        const SizedBox(height: 8),
        ..._section(context, 'Ngoài Top $prizePlaces', chasing),
      ],
    ];
  }

  List<Widget> _section(
    BuildContext context,
    String title,
    Iterable<BoardEntry> entries,
  ) =>
      <Widget>[
        IconLabel(
          icon: HvpIcons.medal,
          label: title.toUpperCase(),
          style: context.txt.titleS,
        ),
        const SizedBox(height: 8),
        for (final (i, e) in entries.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: MemberRow(
              position: e.position,
              fullName: e.fullName,
              dpTotal: e.dpTotal,
              avatarUrl: e.avatarUrl,
              subtitle: e.rankName,
              isMe: e.isMe,
            ).entrance(i),
          ),
      ];
}

class _SeasonHeader extends StatelessWidget {
  const _SeasonHeader({required this.board});

  final YearlyBoard board;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return HvpCard(
      child: Row(
        children: <Widget>[
          Icon(HvpIcons.trophy, size: 36, color: context.hvp.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('MÙA ${board.year}', style: t.titleL),
                Text('01/01/${board.year} – 31/12/${board.year}',
                    style: t.bodySmall),
                Text(
                  '${formatInt(board.totalRanked)} học viên có DP trong mùa',
                  style: t.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
