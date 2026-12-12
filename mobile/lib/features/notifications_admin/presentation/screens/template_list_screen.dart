import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../domain/notification_template.dart';
import '../../domain/template_catalog.dart';
import '../notification_admin_providers.dart';

/// NTF-10: the automatic notifications of the tenant; tapping one edits it.
class TemplateListScreen extends ConsumerWidget {
  const TemplateListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = ref.watch(notificationTemplatesProvider);
    Future<void> reload() async {
      ref.invalidate(notificationTemplatesProvider);
      await ref.read(notificationTemplatesProvider.future);
    }

    return Scaffold(
      appBar: const HvpAppBar(
          title: 'Mẫu thông báo', titleIcon: HvpIcons.megaphoneFill),
      body: AsyncBody<List<NotificationTemplate>>(
        value: templates,
        onRetry: () => ref.invalidate(notificationTemplatesProvider),
        builder: (context, items) => HvpRefresh(
          onRefresh: reload,
          child: items.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: <Widget>[
                    EmptyState(
                      icon: HvpIcons.megaphone,
                      title: 'Chưa có mẫu thông báo',
                      message: 'Hệ thống chưa tạo mẫu thông báo cho cơ sở này.',
                      actionLabel: 'Tải lại',
                      onAction: () =>
                          ref.invalidate(notificationTemplatesProvider),
                    ),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: items.length,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _TemplateTile(template: items[index]),
                  ),
                ),
        ),
      ),
    );
  }
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({required this.template});

  final NotificationTemplate template;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final info = TemplateCatalog.of(template);
    final state = template.isEnabled ? 'Đang bật' : 'Đã tắt';
    return HvpCard(
      onTap: () => context
          .push<void>(AdminPaths.notificationTemplate(template.eventType)),
      semanticLabel: '${info.name}. $state',
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(info.name, style: t.titleS),
                if (info.timing.isNotEmpty) Text(info.timing, style: t.caption),
                const SizedBox(height: 6),
                Text(
                  template.title,
                  style: t.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                StatusChip(
                  label: state,
                  tone:
                      template.isEnabled ? ChipTone.success : ChipTone.neutral,
                ),
              ],
            ),
          ),
          Icon(HvpIcons.caretRight, color: c.textMuted),
        ],
      ),
    );
  }
}
