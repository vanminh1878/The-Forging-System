import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_filter_chip.dart';
import '../../../../core/widgets/hvp_pagination_bar.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../domain/rank_trial.dart';
import '../providers/rank_trial_providers.dart';
import '../widgets/rank_trial_tile.dart';

/// Requests waiting for a decision: the coach "Rank Trial" tab (RT-05) and the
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
        title: 'Duyệt Rank Trial',
        titleIcon: HvpIcons.trophy,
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
        if (_isAdmin)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Wrap(
              spacing: 8,
              children: <Widget>[
                HvpFilterChip(
                  label: 'Chờ Admin duyệt',
                  icon: HvpIcons.trophy,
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
                    : <Widget>[
                        Text(
                          '${result.total} yêu cầu đang chờ',
                          style: context.txt.caption,
                        ),
                        const SizedBox(height: 8),
                        for (final trial in result.items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: RankTrialTile(
                              trial: trial,
                              onTap: () => _open(trial),
                            ),
                          ),
                        HvpPaginationBar(
                          page: result.page,
                          totalPages: result.totalPages,
                          onPageChanged: (page) => setState(() => _page = page),
                        ),
                      ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _empty(({RankTrialApprover? approver, int page}) filter) {
    // Deciding the last request of a page leaves that page empty.
    if (filter.page > 1) {
      return EmptyState(
        icon: HvpIcons.trophy,
        title: 'Trang này không còn yêu cầu',
        actionLabel: 'Về trang đầu',
        onAction: () => setState(() => _page = 1),
      );
    }
    return EmptyState(
      icon: HvpIcons.trophy,
      title: 'Không có yêu cầu nào đang chờ',
      message: 'Yêu cầu Rank Trial mới của học viên sẽ hiện ở đây.',
      actionLabel: 'Tải lại',
      onAction: () => ref.invalidate(rankTrialQueueProvider(filter)),
    );
  }
}
