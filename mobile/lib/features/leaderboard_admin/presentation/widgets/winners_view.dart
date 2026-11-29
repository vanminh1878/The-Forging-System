import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../branch_admin/presentation/widgets/branch_reason_sheet.dart';
import '../../../leaderboard/domain/leaderboard.dart';
import '../../domain/leaderboard_admin.dart';
import '../leaderboard_admin_providers.dart';
import 'winner_card.dart';

/// Winners of a closed season, with the handover of each prize.
class WinnersView extends ConsumerWidget {
  const WinnersView({super.key, required this.year});

  final int year;

  Future<void> _award(
    BuildContext context,
    WidgetRef ref,
    AdminWinner winner,
  ) async {
    final done = await showReasonSheet(
      context,
      title: 'Trao phần thưởng',
      warning: '${winner.fullName} · Hạng ${winner.position} · '
          '${winner.prize ?? 'Chưa có phần thưởng'}.\n'
          'Sau khi xác nhận sẽ không hoàn tác được.',
      fieldLabel: 'Ghi chú trao quà',
      confirmLabel: 'Xác nhận đã trao',
      required: true,
      submit: leaderboardAdminSubmitProvider,
      onConfirm: (note) =>
          ref.read(leaderboardAdminRepositoryProvider).award(winner.id, note!),
    );
    if (done != true || !context.mounted) return;
    ref.invalidate(adminWinnersProvider(year));
    ref.invalidate(adminSeasonsProvider);
    HvpToast.success(context, 'Đã ghi nhận trao quà cho ${winner.fullName}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = adminWinnersProvider(year);
    return AsyncBody<AdminSeasonWinners>(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      builder: (context, data) {
        final closed = data.season.status == SeasonStatus.closed;
        return HvpRefresh(
          onRefresh: () => ref.refresh(provider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: <Widget>[
              if (data.items.isEmpty)
                EmptyState(
                  icon: HvpIcons.trophyBold,
                  title: closed ? 'Không có người trúng' : 'Chưa chốt mùa',
                  message: closed
                      ? 'Mùa này không có học viên nào có DP.'
                      : 'Danh sách trúng thưởng có sau khi mùa giải kết thúc.',
                  actionLabel: 'Xem phần thưởng',
                  onAction: () => DefaultTabController.of(context).animateTo(0),
                )
              else ...<Widget>[
                Text(
                  data.season.pendingCount == 0
                      ? 'Đã trao hết phần thưởng.'
                      : 'Còn ${data.season.pendingCount} phần thưởng chưa trao.',
                  style: context.txt.titleS,
                ),
                const SizedBox(height: 10),
                for (final winner in data.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: WinnerCard(
                      winner: winner,
                      onAward: () => _award(context, ref, winner),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
