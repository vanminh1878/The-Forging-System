import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/hvp_context.dart';
import '../../../core/design/hvp_icons.dart';
import '../../../core/widgets/async_body.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/hvp_app_bar.dart';
import '../../../core/widgets/hvp_button.dart';
import '../../../core/widgets/hvp_card.dart';
import '../../../core/widgets/hvp_text_field.dart';
import '../domain/dashboard_summary.dart';
import 'admin_dashboard_providers.dart';

class DashboardRiskListScreen extends ConsumerStatefulWidget {
  const DashboardRiskListScreen({super.key, this.branchId});
  final String? branchId;

  @override
  ConsumerState<DashboardRiskListScreen> createState() =>
      _DashboardRiskListScreenState();
}

class _DashboardRiskListScreenState
    extends ConsumerState<DashboardRiskListScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filter = (branchId: widget.branchId, query: _query);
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
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Expanded(
          child: AsyncBody<List<DashboardRisk>>(
            value: risks,
            onRetry: () => ref.invalidate(dashboardRiskListProvider(filter)),
            builder: (_, items) => items.isEmpty
                ? const EmptyState(
                    icon: HvpIcons.checkCircle,
                    title: 'Không có học viên phù hợp')
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, index) => _RiskCard(
                        risk: items[index], branchId: widget.branchId),
                  ),
          ),
        ),
      ]),
    );
  }
}

class _RiskCard extends ConsumerWidget {
  const _RiskCard({required this.risk, required this.branchId});
  final DashboardRisk risk;
  final String? branchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => HvpCard(
        accent: context.hvp.red,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(risk.fullName, style: context.txt.titleS),
              const SizedBox(height: 4),
              Text(risk.reasons.join(' · '), style: context.txt.bodySmall),
              const SizedBox(height: 10),
              HvpButton.primary(
                label: 'Gửi lời nhắc',
                icon: HvpIcons.send,
                small: true,
                onPressed: () async {
                  try {
                    await ref
                        .read(adminDashboardRepositoryProvider)
                        .remindRiskMember(risk.memberId, branchId: branchId);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Đã gửi lời nhắc.')));
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Không thể gửi lời nhắc.')));
                    }
                  }
                },
              ),
            ]),
      );
}
