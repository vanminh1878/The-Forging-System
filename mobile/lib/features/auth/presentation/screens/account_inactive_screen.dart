import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../domain/inactive_account.dart';
import '../providers/auth_controller.dart';
import '../widgets/auth_scaffold.dart';

const String _frontDeskHint =
    'Vui lòng liên hệ lễ tân tại chi nhánh HVP Boxing gần nhất.';

/// AUTH-10: shown instead of the app to a learner whose account is INACTIVE.
/// Nothing to load here: the refusal that opened it carries all the content.
class AccountInactiveScreen extends ConsumerWidget {
  const AccountInactiveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(authControllerProvider.select((s) => s.inactive));
    final record = account?.record;
    final desks = account?.frontDesks ?? const <FrontDesk>[];
    return AuthScaffold(
      // Broken by hand: the last word would otherwise wrap on its own.
      title: 'Tài khoản\nkhông hoạt động',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (account != null)
            InlineBanner(
              message: account.message,
              tone: ChipTone.warning,
              icon: HvpIcons.block,
            ),
          if (record != null) ...<Widget>[
            const SizedBox(height: 16),
            _RecordCard(record: record),
          ],
          const SectionHeader(
              title: 'Liên hệ lễ tân', icon: HvpIcons.storefront),
          if (desks.isEmpty)
            Text(_frontDeskHint, style: context.txt.body)
          else
            for (final desk in desks)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _FrontDeskCard(desk: desk),
              ),
          const SizedBox(height: 14),
          HvpButton.primary(
            label: 'Quay lại đăng nhập',
            icon: HvpIcons.caretLeft,
            expand: true,
            onPressed: () =>
                ref.read(authControllerProvider.notifier).dismissInactive(),
          ),
        ],
      ),
    );
  }
}

/// The data that is kept while the account is inactive.
class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.record});

  final MemberRecord record;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return HvpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Tooltip(
            message: record.fullName,
            child: Text(record.fullName,
                style: t.titleM, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          if (record.memberCode.isNotEmpty)
            Text(record.memberCode,
                style: t.caption.copyWith(color: c.textMuted)),
          const SizedBox(height: 10),
          _Fact(label: 'Hạng', value: record.rankName ?? 'Chưa có'),
          _Fact(label: 'DP', value: formatInt(record.dpBalance)),
          _Fact(label: 'HVP Marks', value: formatInt(record.marksBalance)),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label,
                style: t.bodySmall.copyWith(color: context.hvp.textMuted)),
            const SizedBox(width: 16),
            Expanded(
              child: Text(value, style: t.body, textAlign: TextAlign.end),
            ),
          ],
        ),
      ),
    );
  }
}

class _FrontDeskCard extends StatelessWidget {
  const _FrontDeskCard({required this.desk});

  final FrontDesk desk;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final address = desk.address;
    final hours = desk.openingHours;
    return HvpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Tooltip(
            message: desk.name,
            child: Text(desk.name,
                style: t.titleS, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          if (desk.isHome) ...<Widget>[
            const SizedBox(height: 6),
            const StatusChip(label: 'Chi nhánh của bạn', tone: ChipTone.gold),
          ],
          if (address != null) ...<Widget>[
            const SizedBox(height: 6),
            IconLabel(icon: HvpIcons.mapPin, label: address),
          ],
          if (hours != null) ...<Widget>[
            const SizedBox(height: 6),
            IconLabel(icon: HvpIcons.clock, label: 'Giờ mở cửa: $hours'),
          ],
        ],
      ),
    );
  }
}
