import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/form_focus.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../domain/notification_admin_rules.dart';
import '../../domain/notification_template.dart';
import '../../domain/template_catalog.dart';
import '../notification_admin_providers.dart';
import '../widgets/admin_confirm_dialog.dart';
import '../widgets/message_field.dart';

/// NTF-11: edit the title, body and on/off switch of one template.
class TemplateEditScreen extends ConsumerWidget {
  const TemplateEditScreen({super.key, required this.eventType});

  final String eventType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: const HvpAppBar(
          title: 'Sửa mẫu thông báo', titleIcon: HvpIcons.pencil),
      body: AsyncBody<List<NotificationTemplate>>(
        value: ref.watch(notificationTemplatesProvider),
        onRetry: () => ref.invalidate(notificationTemplatesProvider),
        builder: (context, items) {
          final found = items.where((t) => t.eventType == eventType);
          if (found.isEmpty) {
            return EmptyState(
              icon: HvpIcons.megaphone,
              title: 'Không tìm thấy mẫu',
              actionLabel: 'Quay lại',
              onAction: () => _leave(context),
            );
          }
          return _TemplateForm(
              key: ValueKey<String>(eventType), template: found.first);
        },
      ),
    );
  }
}

void _leave(BuildContext context) {
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.pop();
  } else {
    context.go(AdminPaths.notificationTemplates);
  }
}

class _TemplateForm extends ConsumerStatefulWidget {
  const _TemplateForm({super.key, required this.template});

  final NotificationTemplate template;

  @override
  ConsumerState<_TemplateForm> createState() => _TemplateFormState();
}

class _TemplateFormState extends ConsumerState<_TemplateForm> {
  final _titleForm = GlobalKey<FormState>();
  final _bodyForm = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.template.title);
  late final _body = TextEditingController(text: widget.template.body);
  final _titleFocus = FocusNode();
  final _bodyFocus = FocusNode();
  late final TemplateInfo _info = TemplateCatalog.of(widget.template);
  late bool _enabled = widget.template.isEnabled;

  /// Covers the confirm dialog too, so a second tap cannot save twice.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      if (mounted) ref.read(templateSubmitProvider.notifier).reset();
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _titleFocus.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _title.text != widget.template.title ||
      _body.text != widget.template.body ||
      _enabled != widget.template.isEnabled;

  String? _titleError(String? v) =>
      NotificationAdminRules.title(v) ??
      NotificationAdminRules.variables(v ?? '', _info.variables.keys);

  String? _bodyError(String? v) =>
      NotificationAdminRules.body(v) ??
      NotificationAdminRules.variables(v ?? '', _info.variables.keys);

  Future<void> _save() async {
    if (_busy) return;
    _titleForm.currentState?.validate();
    _bodyForm.currentState?.validate();
    if (!focusFirstInvalid(<(FocusNode, String? Function())>[
      (_titleFocus, () => _titleError(_title.text)),
      (_bodyFocus, () => _bodyError(_body.text)),
    ])) {
      return;
    }
    _busy = true;
    try {
      if (widget.template.isEnabled && !_enabled) {
        final accepted = await confirmAdminAction(
          context,
          title: 'Tắt thông báo này?',
          message: 'Học viên sẽ không nhận thông báo "${_info.name}" nữa '
              'cho đến khi bạn bật lại.',
          confirmLabel: 'Tắt',
          danger: true,
        );
        if (!accepted || !mounted) return;
      }
      final repo = ref.read(notificationAdminRepositoryProvider);
      final update = TemplateUpdate(
          title: _title.text, body: _body.text, isEnabled: _enabled);
      final ok = await ref
          .read(templateSubmitProvider.notifier)
          .run(() => repo.updateTemplate(widget.template.eventType, update));
      if (!mounted || !ok) return;
      ref.invalidate(notificationTemplatesProvider);
      HvpToast.success(context, 'Đã lưu mẫu thông báo.');
      _leave(context);
    } finally {
      _busy = false;
    }
  }

  Future<void> _onBack() async {
    if (ref.read(templateSubmitProvider).submitting) return;
    if (await confirmDiscard(context) && mounted) _leave(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final submit = ref.watch(templateSubmitProvider);
    const gap = SizedBox(height: 14);
    return PopScope(
      canPop: !_dirty && !submit.submitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(_info.name, style: t.titleM),
            if (_info.timing.isNotEmpty) Text(_info.timing, style: t.caption),
            gap,
            MessageField(
              formKey: _titleForm,
              label: 'Tiêu đề',
              controller: _title,
              focusNode: _titleFocus,
              validator: _titleError,
              maxLength: NotificationAdminRules.titleMax,
              autofocus: true,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _bodyFocus.requestFocus(),
            ),
            gap,
            MessageField(
              formKey: _bodyForm,
              label: 'Nội dung',
              controller: _body,
              focusNode: _bodyFocus,
              validator: _bodyError,
              maxLength: NotificationAdminRules.bodyMax,
              maxLines: 5,
              onChanged: (_) => setState(() {}),
            ),
            gap,
            if (_info.variables.isEmpty)
              Text('Mẫu này không dùng biến.', style: t.caption)
            else ...<Widget>[
              Text('Biến dùng được', style: t.caption),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final name in _info.variables.keys)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: c.surfaceHigh,
                        border: Border.all(color: c.border),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('{$name}', style: t.bodySmall),
                    ),
                ],
              ),
            ],
            gap,
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Gửi thông báo này', style: t.bodyL),
              subtitle: Text(
                  'Khi tắt, học viên không nhận thông báo tự động này.',
                  style: t.caption),
              value: _enabled,
              onChanged: submit.submitting
                  ? null
                  : (v) => setState(() => _enabled = v),
            ),
            gap,
            Text('Xem trước (dữ liệu mẫu)', style: t.caption),
            const SizedBox(height: 6),
            HvpCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                      NotificationAdminRules.preview(
                          _title.text.trim(), _info.variables),
                      style: t.titleS),
                  const SizedBox(height: 4),
                  Text(
                      NotificationAdminRules.preview(
                          _body.text.trim(), _info.variables),
                      style: t.bodySmall),
                ],
              ),
            ),
            gap,
            if (submit.error != null) ...<Widget>[
              InlineBanner(message: submit.error!),
              gap,
            ],
            HvpButton.primary(
              label: submit.submitting ? 'Đang xử lý…' : 'Lưu',
              icon: HvpIcons.check,
              loading: submit.submitting,
              expand: true,
              onPressed: _save,
            ),
            const SizedBox(height: 10),
            HvpButton.secondary(
              label: 'Hủy',
              expand: true,
              onPressed: submit.submitting
                  ? null
                  : () => _dirty ? _onBack() : _leave(context),
            ),
          ],
        ),
      ),
    );
  }
}
