import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/design/tape_divider.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_filter_chip.dart';
import '../../../../core/widgets/hvp_pagination_bar.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/rank_trial.dart';
import '../providers/rank_trial_providers.dart';
import '../widgets/rank_trial_hero_card.dart';
import '../widgets/rank_trial_tile.dart';

/// Where the admin finds the trials the default filter leaves out.
const String _coachHint = 'Thí sinh do Coach chấm nằm ở mục “Tất cả”.';

/// Learners waiting for a decision: the coach "Rank Trial" tab (RT-05) and the
/// admin approval list (RT-07).
class RankTrialQueueScreen extends ConsumerStatefulWidget {
  const RankTrialQueueScreen({super.key, required this.audience});

  final RankTrialAudience audience;

  @override
  ConsumerState<RankTrialQueueScreen> createState() =>
      _RankTrialQueueScreenState();
}

class _RankTrialQueueScreenState extends ConsumerState<RankTrialQueueScreen> {
  /// Admins start on the ranks only they can approve.
  late RankTrialApprover? _approver = _isAdmin ? RankTrialApprover.admin : null;
  int _page = 1;

  bool get _isAdmin => widget.audience == RankTrialAudience.admin;

  ({RankTrialApprover? approver, int page}) get _filter =>
      (approver: _approver, page: _page);

  void _setApprover(RankTrialApprover? value) => setState(() {
        _approver = value;
        _page = 1;
      });

  Future<void> _open(RankTrial trial) async {
    await context.push<void>(
      _isAdmin
          ? AdminPaths.rankTrialDetail(trial.id)
          : CoachPaths.rankTrialDetail(trial.id),
    );
    // Whatever happened on the detail screen, the queue may have moved.
    if (mounted) ref.invalidate(rankTrialQueueProvider);
  }

  @override
  Widget build(BuildContext context) {
    final content = _content(context);
    if (!_isAdmin) {
      return Material(color: Colors.transparent, child: content);
    }
    return Scaffold(
      appBar: const HvpAppBar(
        title: 'Duyệt thăng cấp',
        titleIcon: HvpIcons.crown,
      ),
      body: content,
    );
  }

  Widget _content(BuildContext context) {
    final filter = _filter;
    final queue = ref.watch(rankTrialQueueProvider(filter));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const RopeLine(),
        if (_isAdmin)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Wrap(
              spacing: 8,
              children: <Widget>[
                HvpFilterChip(
                  label: 'Chờ Admin duyệt',
                  icon: HvpIcons.crown,
                  selected: _approver == RankTrialApprover.admin,
                  onSelected: () => _setApprover(RankTrialApprover.admin),
                ),
                HvpFilterChip(
                  label: 'Tất cả',
                  icon: HvpIcons.users,
                  selected: _approver == null,
                  onSelected: () => _setApprover(null),
                ),
              ],
            ),
          ),
        Expanded(
          child: AsyncBody<RankTrialPage>(
            value: queue,
            onRetry: () => ref.invalidate(rankTrialQueueProvider(filter)),
            builder: (context, result) => HvpRefresh(
              onRefresh: () async {
                ref.invalidate(rankTrialQueueProvider(filter));
                await ref.read(rankTrialQueueProvider(filter).future);
              },
              child: ListView(
                // A new page or filter starts from the top.
                key:
                    ValueKey<({RankTrialApprover? approver, int page})>(filter),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: HvpLayout.tabPagePadding,
                children: result.items.isEmpty
                    ? <Widget>[_empty(filter)]
                    : _queue(result),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _queue(RankTrialPage result) {
    final ladder = ref.watch(rankTrialLadderProvider).valueOrNull ??
        const <int, RankTrialRank>{};
    final now = ref.watch(rankTrialNowProvider);
    // Numbering carries on across pages.
    final offset = (result.page - 1) * rankTrialPageSize;
    // Only the very first learner gets the poster.
    final hero = result.page == 1 ? result.items.first : null;
    final rest = hero == null ? result.items : result.items.sublist(1);

    int? waiting(RankTrial trial) => trial.requestedAt == null
        ? null
        : rankTrialWaitingDays(trial.requestedAt!, now);

    return <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: SectionHeader(
              title: _isAdmin ? 'Thí sinh chờ duyệt' : 'Thí sinh chờ chấm',
              icon: HvpIcons.users,
              padding: const EdgeInsets.only(bottom: 10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 10),
            child: Text(
              '${result.total}',
              style: context.txt.displayS.copyWith(color: context.hvp.gold),
              semanticsLabel: '${result.total} thí sinh đang chờ',
            ),
          ),
        ],
      ),
      if (hero != null)
        RankTrialHeroCard(
          trial: hero,
          number: offset + 1,
          waitingDays: waiting(hero),
          canDecide: widget.audience.canDecide(hero),
          requirement: ladder[hero.targetRankOrder],
          currentName: ladder[hero.currentRankOrder]?.name,
          onTap: () => _open(hero),
        ),
      if (hero != null && rest.isNotEmpty)
        const SectionHeader(
          title: 'Thí sinh tiếp theo',
          icon: HvpIcons.list,
          padding: EdgeInsets.only(top: 18, bottom: 10),
        ),
      for (final (index, trial) in rest.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: RankTrialTile(
            trial: trial,
            number: offset + index + (hero == null ? 1 : 2),
            waitingDays: waiting(trial),
            onTap: () => _open(trial),
          ),
        ),
      if (_isAdmin && _approver == RankTrialApprover.admin)
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Center(
            child: IconLabel(icon: HvpIcons.info, label: _coachHint),
          ),
        ),
      HvpPaginationBar(
        page: result.page,
        totalPages: result.totalPages,
        onPageChanged: (page) => setState(() => _page = page),
      ),
    ];
  }

  Widget _empty(({RankTrialApprover? approver, int page}) filter) {
    // Deciding the last request of a page leaves that page empty.
    if (filter.page > 1) {
      return EmptyState(
        icon: HvpIcons.trophy,
        title: 'Trang này không còn thí sinh',
        actionLabel: 'Về trang đầu',
        onAction: () => setState(() => _page = 1),
      );
    }
    return EmptyState(
      icon: HvpIcons.trophy,
      title: 'Không có thí sinh nào đang chờ',
      message: filter.approver == RankTrialApprover.admin
          ? _coachHint
          : 'Học viên gửi yêu cầu Rank Trial sẽ hiện ở đây.',
      actionLabel: 'Tải lại',
      onAction: () => ref.invalidate(rankTrialQueueProvider(filter)),
    );
  }
}
