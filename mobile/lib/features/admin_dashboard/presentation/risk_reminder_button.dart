import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/hvp_icons.dart';
import '../../../core/widgets/hvp_button.dart';
import 'admin_dashboard_providers.dart';

class RiskReminderButton extends ConsumerStatefulWidget {
  const RiskReminderButton(
      {super.key,
      required this.memberId,
      this.branchId,
      this.branchIds = const []});
  final String memberId;
  final String? branchId;
  final List<String> branchIds;

  @override
  ConsumerState<RiskReminderButton> createState() => _RiskReminderButtonState();
}

class _RiskReminderButtonState extends ConsumerState<RiskReminderButton> {
  bool _sending = false;

  Future<void> _send() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await ref.read(adminDashboardRepositoryProvider).remindRiskMember(
          widget.memberId,
          branchId: widget.branchId,
          branchIds: widget.branchIds);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Đã gửi lời nhắc.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không thể gửi lời nhắc.')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => HvpButton.primary(
        label: _sending ? 'Đang xử lý…' : 'Gửi lời nhắc',
        icon: HvpIcons.send,
        small: true,
        onPressed: _sending ? null : _send,
      );
}
