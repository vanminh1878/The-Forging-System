import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_text_field.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../branch_admin/presentation/widgets/branch_reason_sheet.dart';
import '../../../leaderboard/domain/leaderboard.dart';
import '../../../leaderboard/domain/leaderboard_rules.dart';
import '../../../leaderboard/domain/season_results.dart';
import '../../domain/leaderboard_admin.dart';
import '../../domain/leaderboard_admin_rules.dart';
import '../leaderboard_admin_providers.dart';

/// The four prizes of a season. A closed season is shown read only.
class PrizeForm extends ConsumerStatefulWidget {
  const PrizeForm({super.key, required this.year, this.season});

  final int year;

  /// Null while the season does not exist yet: saving creates it.
  final AdminSeason? season;

  @override
  ConsumerState<PrizeForm> createState() => _PrizeFormState();
}

class _PrizeFormState extends ConsumerState<PrizeForm>
    with AutomaticKeepAliveClientMixin {
  late SeasonPrizes _saved = widget.season?.prizes ?? const SeasonPrizes();

  /// One field per place group, in the order of [prizeGroups].
  late final List<TextEditingController> _fields = <TextEditingController>[
    for (final (_, prize) in prizeGroups(_saved))
      TextEditingController(text: prize ?? ''),
  ];

  /// Keeps what was typed while the admin looks at the winners tab.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  SeasonPrizes get _input => prizesFromInput(
        top1: _fields[0].text,
        top2: _fields[1].text,
        top3: _fields[2].text,
        top10: _fields[3].text,
      );

  bool get _closed => widget.season?.status == SeasonStatus.closed;

  /// A new season can be saved with no prize at all; an existing one needs a change.
  bool get _canSave => widget.season == null || !samePrizes(_input, _saved);

  Future<void> _save() async {
    final prizes = _input;
    final done = await showReasonSheet(
      context,
      title: 'Lưu phần thưởng',
      confirmLabel: 'Xác nhận lưu',
      required: true,
      submit: leaderboardAdminSubmitProvider,
      onConfirm: (reason) => ref
          .read(leaderboardAdminRepositoryProvider)
          .savePrizes(widget.year, prizes, reason!),
    );
    if (done != true || !mounted) return;
    setState(() => _saved = prizes);
    ref.invalidate(adminSeasonsProvider);
    HvpToast.success(context, 'Đã lưu phần thưởng mùa ${widget.year}');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final labels = prizeGroups(_saved).map((group) => group.$1).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: <Widget>[
        if (_closed)
          const InlineBanner(
            tone: ChipTone.info,
            message: 'Mùa giải đã chốt, không sửa được phần thưởng.',
          )
        else
          const InlineBanner(
            tone: ChipTone.info,
            message: 'Để trống ô nào chưa công bố phần thưởng. '
                'Hạng 4 – $prizePlaces: mỗi người nhận một phần.',
          ),
        for (var i = 0; i < _fields.length; i++) ...<Widget>[
          const SizedBox(height: 14),
          HvpTextField(
            label: labels[i],
            controller: _fields[i],
            maxLength: prizeMaxLength,
            maxLines: 2,
            enabled: !_closed,
            autofocus: i == 0 && widget.season == null,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
          ),
        ],
        if (!_closed) ...<Widget>[
          const SizedBox(height: 24),
          HvpButton.primary(
            label: widget.season == null
                ? 'Tạo mùa ${widget.year}'
                : 'Lưu phần thưởng',
            expand: true,
            onPressed: _canSave ? _save : null,
          ),
        ],
      ],
    );
  }
}
