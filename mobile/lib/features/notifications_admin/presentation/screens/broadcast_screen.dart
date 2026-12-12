import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/branch/branch.dart';
import '../../../../core/branch/branch_providers.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/error/api_exception.dart';
import '../../../../core/widgets/branch_picker.dart';
import '../../../../core/widgets/form_focus.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_bottom_sheet.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_filter_chip.dart';
import '../../../../core/widgets/hvp_text_field.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../../fighter_record/domain/rank_models.dart';
import '../../domain/broadcast.dart';
import '../../domain/notification_admin_rules.dart';
import '../notification_admin_providers.dart';
import '../widgets/admin_confirm_dialog.dart';
import '../widgets/message_field.dart';

/// Shown when the connection drops mid-send: the server may already have it.
const String _maybeSent =
    'Mất kết nối khi đang gửi: thông báo có thể đã được gửi. '
    'Hãy kiểm tra trước khi gửi lại để tránh gửi trùng.';

/// NTF-12: send one notification to all learners, a branch or a rank.
class BroadcastScreen extends ConsumerStatefulWidget {
  const BroadcastScreen({super.key});

  @override
  ConsumerState<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _BroadcastScreenState extends ConsumerState<BroadcastScreen> {
  final _rankForm = GlobalKey<FormState>();
  final _titleForm = GlobalKey<FormState>();
  final _bodyForm = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _rankName = TextEditingController();
  final _rankFocus = FocusNode();
  final _titleFocus = FocusNode();
  final _bodyFocus = FocusNode();
  BroadcastScope _scope = BroadcastScope.all;
  Branch? _branch;
  String? _rankId;
  bool _branchMissing = false;

  /// Covers the confirm dialog too, so a second tap cannot send twice.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      if (mounted) ref.read(broadcastSubmitProvider.notifier).reset();
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _rankName.dispose();
    _rankFocus.dispose();
    _titleFocus.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _title.text.isNotEmpty ||
      _body.text.isNotEmpty ||
      _scope != BroadcastScope.all;

  String? _rankError() =>
      _scope == BroadcastScope.rank && _rankId == null ? 'Chọn hạng.' : null;

  String get _audience => switch (_scope) {
        BroadcastScope.all => 'tất cả học viên',
        BroadcastScope.branch => 'học viên thuộc chi nhánh ${_branch?.name}',
        BroadcastScope.rank => 'học viên hạng ${_rankName.text}',
      };

  Future<void> _pickRank() async {
    final ranks = ref.read(broadcastRanksProvider);
    final list = ranks.valueOrNull;
    if (list == null || list.isEmpty) {
      ref.invalidate(broadcastRanksProvider);
      return;
    }
    final picked = await showOptionSheet<String>(
      context,
      title: 'Hạng',
      selected: _rankId ?? '',
      options: <SheetOption<String>>[
        for (final r in list)
          SheetOption<String>(
              value: r.id,
              label: r.nameEn,
              subtitle: r.nameVi,
              icon: HvpIcons.trophy),
      ],
    );
    if (picked == null || !mounted) return;
    final RankInfo rank = list.firstWhere((r) => r.id == picked);
    setState(() {
      _rankId = rank.id;
      _rankName.text = rank.nameEn;
    });
    _rankForm.currentState?.validate();
  }

  Future<void> _send() async {
    if (_busy) return;
    _rankForm.currentState?.validate();
    _titleForm.currentState?.validate();
    _bodyForm.currentState?.validate();
    final branchMissing = _scope == BroadcastScope.branch && _branch == null;
    setState(() => _branchMissing = branchMissing);
    final fieldsOk = focusFirstInvalid(<(FocusNode, String? Function())>[
      (_rankFocus, _rankError),
      (_titleFocus, () => NotificationAdminRules.title(_title.text)),
      (_bodyFocus, () => NotificationAdminRules.body(_body.text)),
    ]);
    if (branchMissing || !fieldsOk) return;

    _busy = true;
    try {
      // Keeps the closing dialog from handing focus back to a field that is
      // about to be emptied (which would flag it as missing).
      FocusManager.instance.primaryFocus?.unfocus();
      final accepted = await confirmAdminAction(
        context,
        title: 'Gửi thông báo?',
        message: 'Gửi tới $_audience. Thông báo đã gửi không thể thu hồi.',
        confirmLabel: 'Gửi',
      );
      if (!accepted || !mounted) return;
      final input = BroadcastInput(
        scope: _scope,
        branchId: _branch?.id,
        rankId: _rankId,
        title: _title.text,
        body: _body.text,
      );
      final repo = ref.read(notificationAdminRepositoryProvider);
      var audience = 0;
      final ok = await ref.read(broadcastSubmitProvider.notifier).run(() async {
        try {
          audience = (await repo.sendBroadcast(input)).audienceCount;
        } on ApiException catch (e) {
          if (!e.isNetwork) rethrow;
          throw ApiException(code: e.code, message: _maybeSent);
        }
      });
      if (!mounted || !ok) return;
      if (audience == 0) {
        HvpToast.show(
            context, 'Đã gửi, nhưng không có học viên nào trong phạm vi này.',
            type: ToastType.warning);
      } else {
        HvpToast.success(context, 'Đã gửi tới $audience học viên.');
      }
      _clear();
    } finally {
      _busy = false;
    }
  }

  void _clear() {
    _rankForm.currentState?.reset();
    _titleForm.currentState?.reset();
    _bodyForm.currentState?.reset();
    setState(() {
      _title.clear();
      _body.clear();
      _rankName.clear();
      _scope = BroadcastScope.all;
      _branch = null;
      _rankId = null;
      _branchMissing = false;
    });
  }

  void _leave() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go(AdminPaths.notifications);
    }
  }

  Future<void> _onBack() async {
    if (ref.read(broadcastSubmitProvider).submitting) return;
    if (await confirmDiscard(context) && mounted) _leave();
  }

  void _selectScope(BroadcastScope scope) => setState(() {
        _scope = scope;
        _branchMissing = false;
      });

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final c = context.hvp;
    final submit = ref.watch(broadcastSubmitProvider);
    const gap = SizedBox(height: 14);
    return PopScope(
      canPop: !_dirty && !submit.submitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        appBar: const HvpAppBar(
            title: 'Gửi thông báo chung', titleIcon: HvpIcons.send),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Nothing can be changed while the request is on its way.
              AbsorbPointer(
                absorbing: submit.submitting,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text('Phạm vi *', style: t.caption),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        HvpFilterChip(
                          label: 'Tất cả',
                          icon: HvpIcons.users,
                          selected: _scope == BroadcastScope.all,
                          onSelected: () => _selectScope(BroadcastScope.all),
                        ),
                        HvpFilterChip(
                          label: 'Chi nhánh',
                          icon: HvpIcons.mapPin,
                          selected: _scope == BroadcastScope.branch,
                          onSelected: () => _selectScope(BroadcastScope.branch),
                        ),
                        HvpFilterChip(
                          label: 'Hạng',
                          icon: HvpIcons.trophy,
                          selected: _scope == BroadcastScope.rank,
                          onSelected: () => _selectScope(BroadcastScope.rank),
                        ),
                      ],
                    ),
                    gap,
                    if (_scope == BroadcastScope.branch) ...<Widget>[
                      BranchPicker(
                        label: 'Chi nhánh *',
                        selectedId: _branch?.id,
                        onChanged: (b) => setState(() {
                          _branch = b;
                          _branchMissing = false;
                        }),
                      ),
                      if (ref.watch(branchesProvider).hasError) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                            'Không tải được danh sách chi nhánh. Chạm vào ô để thử lại.',
                            style: t.bodySmall.copyWith(color: c.red)),
                      ] else if (_branchMissing) ...<Widget>[
                        const SizedBox(height: 6),
                        Text('Chọn chi nhánh.',
                            style: t.bodySmall.copyWith(color: c.red)),
                      ],
                      gap,
                    ],
                    if (_scope == BroadcastScope.rank) ...<Widget>[
                      Form(
                        key: _rankForm,
                        child: HvpTextField(
                          label: 'Hạng',
                          controller: _rankName,
                          focusNode: _rankFocus,
                          required: true,
                          readOnly: true,
                          suffixIcon: HvpIcons.caretDown,
                          helper: ref.watch(broadcastRanksProvider).when(
                                data: (_) => null,
                                loading: () => 'Đang tải danh sách hạng...',
                                error: (_, __) =>
                                    'Không tải được danh sách hạng. Chạm để thử lại.',
                              ),
                          validator: (_) => _rankError(),
                          onTap: _pickRank,
                        ),
                      ),
                      gap,
                    ],
                    MessageField(
                      formKey: _titleForm,
                      label: 'Tiêu đề',
                      controller: _title,
                      focusNode: _titleFocus,
                      validator: NotificationAdminRules.title,
                      maxLength: NotificationAdminRules.titleMax,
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
                      validator: NotificationAdminRules.body,
                      maxLength: NotificationAdminRules.bodyMax,
                      maxLines: 5,
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
              ),
              gap,
              if (submit.error != null) ...<Widget>[
                InlineBanner(message: submit.error!),
                gap,
              ],
              HvpButton.primary(
                label: submit.submitting ? 'Đang xử lý…' : 'Gửi thông báo',
                icon: HvpIcons.send,
                loading: submit.submitting,
                expand: true,
                onPressed: _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
