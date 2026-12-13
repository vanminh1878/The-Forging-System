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
            builder: (_, page) => page.items.isEmpty && page.page <= 1
                ? EmptyState(
                    icon: HvpIcons.checkCircle,
                    title: 'Không có học viên phù hợp',
                    actionLabel: 'Quay lại',
                    onAction: () => Navigator.of(context).maybePop())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
                    children: <Widget>[
                      Text('${page.total} học viên',
                          style: context.txt.caption),
                      if (page.items.isEmpty)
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
                          onPageChanged: (value) =>
                              setState(() => _page = value)),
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
              if (risk.membershipName != null)
                Text('${risk.membershipName} · Đang hoạt động',
                    style: context.txt.caption),
              const SizedBox(height: 4),
              RiskReasonLabels(reasons: risk.reasons),
              const SizedBox(height: 10),
              RiskReminderButton(
                  memberId: risk.memberId,
                  branchId: branchId,
                  branchIds: branchIds),
            ]),
      );
}
