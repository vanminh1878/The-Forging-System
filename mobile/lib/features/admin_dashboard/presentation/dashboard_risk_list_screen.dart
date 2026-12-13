import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/hvp_context.dart';
import '../../../core/design/hvp_icons.dart';
import '../../../core/widgets/async_body.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/hvp_app_bar.dart';
import '../../../core/widgets/hvp_card.dart';
import '../../../core/widgets/hvp_text_field.dart';
import '../../../core/widgets/hvp_pagination_bar.dart';
import '../../../core/widgets/hvp_button.dart';
import '../../reception_memberships/presentation/reception_memberships_providers.dart';
import '../../reception_memberships/presentation/widgets/member_header_card.dart';
import '../../reception_memberships/presentation/widgets/package_panel.dart';
import '../../reception_memberships/domain/member_models.dart';
import '../domain/dashboard_summary.dart';
import 'admin_dashboard_providers.dart';
import 'risk_reminder_button.dart';
import 'risk_reason_labels.dart';

class DashboardRiskListScreen extends ConsumerStatefulWidget {
  const DashboardRiskListScreen(
      {super.key, this.branchId, this.branchIds = const []});
  final String? branchId;
  final List<String> branchIds;

  @override
  ConsumerState<DashboardRiskListScreen> createState() =>
      _DashboardRiskListScreenState();
}

class _DashboardRiskListScreenState
    extends ConsumerState<DashboardRiskListScreen> {
  String _query = '';
  int _page = 1;

  @override
  Widget build(BuildContext context) {
    final filter = (
      branchId: widget.branchId,
      query: _query,
      page: _page,
      branches: widget.branchIds.join(',')
    );
    final risks = ref.watch(dashboardRiskListProvider(filter));
    return Scaffold(
      appBar: const HvpAppBar(
          title: 'Có thể không gia hạn', titleIcon: HvpIcons.warning),
      body: Column(children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: HvpTextField(
            label: 'Tìm học viên',
            hint: 'Nhập họ và tên',
            prefixIcon: HvpIcons.search,
            maxLength: 100,
            textInputAction: TextInputAction.search,
            onChanged: (value) => setState(() {
              _query = value;
              _page = 1;
            }),
          ),
        ),
        Expanded(
          child: AsyncBody<DashboardRiskPage>(
            value: risks,
            onRetry: () => ref.invalidate(dashboardRiskListProvider(filter)),
            builder: (_, page) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
              children: <Widget>[
                Text('Có thể không gia hạn', style: context.txt.titleM),
                const SizedBox(height: 6),
                Text('${page.total} học viên có dấu hiệu không gia hạn.',
                    style: context.txt.bodySmall),
                const SizedBox(height: 12),
                if (page.items.isEmpty && page.page <= 1)
                  const EmptyState(
                      icon: HvpIcons.checkCircle,
                      title: 'Không có học viên phù hợp'),
                if (page.items.isEmpty && page.page > 1)
                  Column(children: <Widget>[
                    const EmptyState(
                        icon: HvpIcons.checkCircle,
                        title: 'Không có học viên ở trang này'),
                    TextButton(
                        onPressed: () => setState(() => _page = 1),
                        child: const Text('Về trang đầu')),
                  ]),
                for (final item in page.items)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _RiskCard(
                          risk: item,
                          branchId: widget.branchId,
                          branchIds: widget.branchIds)),
                HvpPaginationBar(
                    page: page.page,
                    totalPages: page.totalPages,
                    onPageChanged: (value) => setState(() => _page = value)),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

class _RiskCard extends ConsumerWidget {
  const _RiskCard(
      {required this.risk, required this.branchId, required this.branchIds});
  final DashboardRisk risk;
  final String? branchId;
  final List<String> branchIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) => HvpCard(
        accent: context.hvp.red,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(risk.fullName, style: context.txt.titleS),
              Text(risk.membershipName ?? 'Chưa có thông tin gói tập',
                  style: context.txt.caption),
              const SizedBox(height: 4),
              RiskReasonLabels(reasons: risk.reasons),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
                HvpButton.secondary(
                  label: 'Xem hồ sơ',
                  small: true,
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => _RiskMemberProfile(memberId: risk.memberId),
                  )),
                ),
                RiskReminderButton(
                    memberId: risk.memberId,
                    branchId: branchId,
                    branchIds: branchIds),
              ]),
            ]),
      );
}

class _RiskMemberProfile extends ConsumerWidget {
  const _RiskMemberProfile({required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: const HvpAppBar(
            title: 'Hồ sơ học viên', titleIcon: HvpIcons.idCard),
        body: AsyncBody<MemberOverview>(
          value: ref.watch(memberOverviewProvider(memberId)),
          onRetry: () => ref.invalidate(memberOverviewProvider(memberId)),
          builder: (_, overview) => ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              MemberHeaderCard(profile: overview.profile),
              const SizedBox(height: 12),
              if (overview.membership.current case final current?)
                PackagePanel(title: 'Gói đang hoạt động', package: current),
              if (overview.membership.scheduled
                  case final scheduled?) ...<Widget>[
                const SizedBox(height: 12),
                PackagePanel(title: 'Gói sắp kích hoạt', package: scheduled),
              ],
              if (overview.membership.current == null &&
                  overview.membership.scheduled == null)
                HvpCard(
                    child: Text('Học viên chưa có gói tập.',
                        style: context.txt.body)),
            ],
          ),
        ),
      );
}
