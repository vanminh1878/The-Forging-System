import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/branch/branch_providers.dart';
import '../../../core/design/hvp_context.dart';
import '../../../core/design/hvp_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_body.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/hvp_button.dart';
import '../../../core/widgets/hvp_card.dart';
import '../../../core/widgets/hvp_filter_chip.dart';
import '../../../core/widgets/hvp_sub_nav.dart';
import '../../../core/widgets/icon_label.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/stat_tile.dart';
import '../domain/dashboard_summary.dart';
import 'admin_dashboard_providers.dart';
import 'dashboard_risk_list_screen.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  // Created in initState: a lazy initializer would first run inside dispose when
  // the summary never loaded, and a ticker cannot be looked up by then.
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this)
      ..addListener(() {
        setState(() {});
      });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final period = ref.watch(dashboardPeriodProvider);
    final branchId = ref.watch(dashboardBranchProvider);
    final branches = ref.watch(branchesProvider).valueOrNull ?? const [];
    return AsyncBody<DashboardSummary>(
      value: ref.watch(adminDashboardProvider),
      onRetry: () => ref.invalidate(adminDashboardProvider),
      builder: (_, data) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(adminDashboardProvider);
          await ref.read(adminDashboardProvider.future);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
          children: <Widget>[
            _Hero(data: data),
            const SizedBox(height: 16),
            SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: <Widget>[
                  HvpFilterChip(
                      label: 'Tháng này',
                      icon: HvpIcons.monthView,
                      selected: period == 'MONTH',
                      onSelected: () => ref
                          .read(dashboardPeriodProvider.notifier)
                          .state = 'MONTH'),
                  const SizedBox(width: 8),
                  HvpFilterChip(
                      label: 'Tuần này',
                      icon: HvpIcons.weekView,
                      selected: period == 'WEEK',
                      onSelected: () => ref
                          .read(dashboardPeriodProvider.notifier)
                          .state = 'WEEK'),
                  const SizedBox(width: 8),
                  HvpFilterChip(
                      label: 'Tất cả chi nhánh',
                      icon: HvpIcons.all,
                      selected: branchId == null,
                      onSelected: () => ref
                          .read(dashboardBranchProvider.notifier)
                          .state = null),
                  for (final branch in branches) ...<Widget>[
                    const SizedBox(width: 8),
                    HvpFilterChip(
                        label: branch.code,
                        icon: HvpIcons.storefront,
                        selected: branchId == branch.id,
                        onSelected: () => ref
                            .read(dashboardBranchProvider.notifier)
                            .state = branch.id)
                  ],
                ])),
            const SizedBox(height: 16),
            _TodoPanel(data: data),
            const SizedBox(height: 16),
            Text('BIỂU ĐỒ & SỐ LIỆU', style: context.txt.label),
            const SizedBox(height: 6),
            HvpSubNav(
              controller: _tabs,
              items: const <HvpSubNavItem>[
                HvpSubNavItem(label: 'Đi học', icon: HvpIcons.chart),
                HvpSubNavItem(label: 'Gia hạn', icon: HvpIcons.ticket),
                HvpSubNavItem(label: 'Điểm & hạng', icon: HvpIcons.medal),
              ],
            ),
            const SizedBox(height: 8),
            if (_tabs.index == 0) ...<Widget>[
              _Activity(data: data.activity),
              const SizedBox(height: 20),
              _GoalsAndChallenges(
                  goal: data.weeklyGoal, challenges: data.challenges),
            ] else if (_tabs.index == 1) ...<Widget>[
              _Retention(retention: data.retention),
              const SizedBox(height: 20),
              _Risks(
                risks: data.risks,
                branchId: branchId,
                onViewAll: () =>
                    Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => DashboardRiskListScreen(branchId: branchId),
                )),
              ),
            ] else ...<Widget>[
              _RanksAndMarks(ranks: data.rankDistribution, marks: data.marks),
              const SizedBox(height: 20),
              _Armory(armory: data.armory),
            ],
          ],
        ),
      ),
    );
  }
}

class _TodoPanel extends StatelessWidget {
  const _TodoPanel({required this.data});
  final DashboardSummary data;

  @override
  Widget build(BuildContext context) => HvpCard(
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('VIỆC CẦN XỬ LÝ', style: context.txt.label),
              const SizedBox(height: 10),
              IconLabel(
                icon: HvpIcons.warning,
                label: '${data.risks.length} học viên có nguy cơ không gia hạn',
                style: context.txt.body,
              ),
              const Divider(),
              IconLabel(
                icon: HvpIcons.gift,
                label: '${data.armory.pendingRedemptions} đơn quà chờ giao',
                style: context.txt.body,
              ),
            ]),
      );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.data});
  final DashboardSummary data;
  @override
  Widget build(BuildContext context) => HvpCard(
      highlighted: true,
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('DASHBOARD', style: context.txt.caption),
            Text('Bức tranh hoạt động', style: context.txt.titleL),
            const SizedBox(height: 4),
            Text('Theo dõi học viên, giữ chân và vận hành phòng tập.',
                style: context.txt.bodySmall),
            const SizedBox(height: 14),
            Row(children: <Widget>[
              Expanded(
                  child: _HeroMetric(
                      value: '${data.activity.weeklyActiveRate}%',
                      label: 'đi tập tuần này')),
              Expanded(
                  child: _HeroMetric(
                      value: '${data.challenges.completionRate}%',
                      label: 'hoàn thành challenge')),
              Expanded(
                  child: _HeroMetric(
                      value: '${data.risks.length}', label: 'có nguy cơ'))
            ]),
          ]));
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(value, style: context.txt.titleM),
        Text(label, style: context.txt.caption, maxLines: 2)
      ]);
}

class _Activity extends StatelessWidget {
  const _Activity({required this.data});
  final DashboardActivity data;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        const SectionHeader(title: 'Hoạt động học viên', icon: HvpIcons.chart),
        const SizedBox(height: 8),
        Row(children: <Widget>[
          Expanded(
              child: StatTile(
                  label: 'Học viên active',
                  value: data.activeMembers,
                  icon: HvpIcons.users)),
          const SizedBox(width: 8),
          Expanded(
              child: StatTile(
                  label: 'Đã đi tập',
                  value: data.attendedMembers,
                  unit: 'người',
                  icon: HvpIcons.calendarCheck))
        ]),
        const SizedBox(height: 8),
        _AttendanceChart(series: data.attendanceSeries),
        const SizedBox(height: 8),
        HvpCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
              Text('TỶ LỆ ĐI TẬP', style: context.txt.label),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                  value: data.attendanceRate / 100, minHeight: 8),
              const SizedBox(height: 6),
              Text('${data.attendanceRate}% học viên active đã có buổi tập.',
                  style: context.txt.bodySmall),
              const SizedBox(height: 4),
              Text(
                  'TB ${data.averageSessionsPerMember.toStringAsFixed(1)} buổi / học viên',
                  style: context.txt.bodySmall)
            ]))
      ]);
}

class _AttendanceChart extends StatelessWidget {
  const _AttendanceChart({required this.series});
  final List<DashboardAttendancePoint> series;

  @override
  Widget build(BuildContext context) {
    final points =
        series.length > 14 ? series.sublist(series.length - 14) : series;
    final max = points.fold(
        0, (value, point) => value > point.count ? value : point.count);
    return HvpCard(
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('HỌC VIÊN ĐI HỌC', style: context.txt.label),
            const SizedBox(height: 4),
            Text('Số lượt check-in được Coach xác nhận mỗi ngày.',
                style: context.txt.bodySmall),
            const SizedBox(height: 14),
            if (points.isEmpty)
              const EmptyState(
                  icon: HvpIcons.chart, title: 'Chưa có dữ liệu điểm danh')
            else
              SizedBox(
                height: 144,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    for (final point in points)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: <Widget>[
                              Text('${point.count}',
                                  style: context.txt.caption),
                              const SizedBox(height: 4),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: FractionallySizedBox(
                                    heightFactor:
                                        max == 0 ? 0 : point.count / max,
                                    widthFactor: .72,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: context.hvp.gold,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                                top: Radius.circular(3)),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(point.day.substring(8),
                                  style: context.txt.caption),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ]),
    );
  }
}

class _GoalsAndChallenges extends StatelessWidget {
  const _GoalsAndChallenges({required this.goal, required this.challenges});
  final DashboardWeeklyGoal goal;
  final DashboardChallenges challenges;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        const SectionHeader(
            title: 'Mục tiêu tuần & thử thách', icon: HvpIcons.objective),
        const SizedBox(height: 8),
        HvpCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
              IconLabel(
                  icon: HvpIcons.fire,
                  label: '${goal.membersAtGoal} học viên đạt 3 buổi/tuần',
                  style: context.txt.titleS),
              const SizedBox(height: 6),
              Text('Tỷ lệ đạt mục tiêu: ${goal.hitRate}%',
                  style: context.txt.bodySmall),
              const SizedBox(height: 8),
              Text(
                  'Giữ streak 4 / 8 / 12 tuần: ${goal.streakRetention.weeks4}% · ${goal.streakRetention.weeks8}% · ${goal.streakRetention.weeks12}%',
                  style: context.txt.bodySmall),
              const Divider(),
              IconLabel(
                  icon: HvpIcons.flag,
                  label:
                      '${challenges.completed}/${challenges.participants} hoàn thành thử thách',
                  style: context.txt.titleS),
              const SizedBox(height: 6),
              Text('Tỷ lệ hoàn thành: ${challenges.completionRate}%',
                  style: context.txt.bodySmall)
            ]))
      ]);
}

class _RanksAndMarks extends StatelessWidget {
  const _RanksAndMarks({required this.ranks, required this.marks});
  final List<DashboardRank> ranks;
  final DashboardMarks marks;
  @override
  Widget build(BuildContext context) {
    final max =
        ranks.fold(0, (value, item) => value > item.count ? value : item.count);
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(title: 'Hạng & HVP Marks', icon: HvpIcons.medal),
          const SizedBox(height: 8),
          HvpCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                Text('PHÂN BỐ HẠNG', style: context.txt.label),
                const SizedBox(height: 10),
                for (final rank in ranks)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(children: <Widget>[
                        SizedBox(
                            width: 28,
                            child:
                                Text('${rank.order}', style: context.txt.mono)),
                        Expanded(
                            child: LinearProgressIndicator(
                                value: max == 0 ? 0 : rank.count / max,
                                minHeight: 7)),
                        const SizedBox(width: 10),
                        Text('${rank.count}', style: context.txt.mono)
                      ]))
              ])),
          const SizedBox(height: 8),
          Row(children: <Widget>[
            Expanded(
                child: StatTile(
                    label: 'Marks đã phát',
                    value: marks.issued,
                    icon: HvpIcons.coins)),
            const SizedBox(width: 8),
            Expanded(
                child: StatTile(
                    label: 'Marks đã đổi',
                    value: marks.redeemed,
                    icon: HvpIcons.gift))
          ]),
          const SizedBox(height: 8),
          HvpCard(
              child: IconLabel(
                  icon: HvpIcons.coins,
                  label: '${formatInt(marks.circulating)} Marks đang lưu hành',
                  style: context.txt.body)),
          const SizedBox(height: 8),
          HvpCard(
              child: IconLabel(
                  icon: HvpIcons.gift,
                  label:
                      'Giá vốn quà đã giao: ${formatInt(marks.giftCostVnd)} đ',
                  style: context.txt.body))
        ]);
  }
}

class _Retention extends StatelessWidget {
  const _Retention({required this.retention});
  final DashboardRetention retention;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        const SectionHeader(title: 'Gia hạn & quay lại', icon: HvpIcons.ticket),
        const SizedBox(height: 8),
        Row(children: <Widget>[
          Expanded(
              child: StatTile(
                  label: 'Gia hạn xong',
                  value: retention.renewalsCompleted,
                  icon: HvpIcons.checkCircle)),
          const SizedBox(width: 8),
          Expanded(
              child: StatTile(
                  label: 'Quay lại tập',
                  value: retention.comebackMembers,
                  icon: HvpIcons.rocket))
        ]),
        const SizedBox(height: 8),
        _RetentionChart(retention: retention),
        const SizedBox(height: 8),
        HvpCard(
            child: Text(
                '${retention.renewalRequests} yêu cầu gia hạn · hoàn tất ${retention.renewalRate}%.',
                style: context.txt.bodySmall))
      ]);
}

class _RetentionChart extends StatelessWidget {
  const _RetentionChart({required this.retention});
  final DashboardRetention retention;

  @override
  Widget build(BuildContext context) {
    final total =
        retention.renewalRequests == 0 ? 1 : retention.renewalRequests;
    final renewedRatio =
        (retention.renewalsCompleted / total).clamp(0, 1).toDouble();
    return HvpCard(
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('GIA HẠN & GIỮ CHÂN', style: context.txt.label),
            const SizedBox(height: 5),
            Text('Tỷ lệ yêu cầu gia hạn đã hoàn tất trong kỳ.',
                style: context.txt.bodySmall),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: renewedRatio, minHeight: 10),
            const SizedBox(height: 8),
            Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text('${retention.renewalsCompleted} hoàn tất',
                      style: context.txt.body),
                  Text('${(renewedRatio * 100).round()}%',
                      style: context.txt.titleS),
                ]),
          ]),
    );
  }
}

class _Risks extends ConsumerWidget {
  const _Risks(
      {required this.risks, required this.branchId, required this.onViewAll});
  final List<DashboardRisk> risks;
  final String? branchId;
  final VoidCallback onViewAll;
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        const SectionHeader(
            title: 'Nguy cơ không gia hạn', icon: HvpIcons.warning),
        const SizedBox(height: 8),
        if (risks.isEmpty)
          const EmptyState(
              icon: HvpIcons.checkCircle, title: 'Chưa có học viên cần nhắc')
        else
          for (final risk in risks.take(3))
            Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: HvpCard(
                    accent: context.hvp.red,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(risk.fullName, style: context.txt.titleS),
                          const SizedBox(height: 4),
                          Text(risk.reasons.join(' · '),
                              style: context.txt.bodySmall),
                          const SizedBox(height: 10),
                          HvpButton.primary(
                              label: 'Gửi lời nhắc',
                              icon: HvpIcons.send,
                              small: true,
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(adminDashboardRepositoryProvider)
                                      .remindRiskMember(risk.memberId,
                                          branchId: branchId);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                            content: Text('Đã gửi lời nhắc.')));
                                  }
                                } catch (_) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                            content: Text(
                                                'Không thể gửi lời nhắc.')));
                                  }
                                }
                              })
                        ]))),
        if (risks.isNotEmpty) ...<Widget>[
          const SizedBox(height: 4),
          HvpButton.secondary(
              label: 'Xem tất cả học viên',
              icon: HvpIcons.search,
              onPressed: onViewAll),
        ]
      ]);
}

class _Armory extends StatelessWidget {
  const _Armory({required this.armory});
  final DashboardArmory armory;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        const SectionHeader(
            title: 'Kho quà & lịch sử đổi', icon: HvpIcons.gift),
        const SizedBox(height: 8),
        Row(children: <Widget>[
          Expanded(
              child: StatTile(
                  label: 'Chờ giao',
                  value: armory.pendingRedemptions,
                  icon: HvpIcons.handover)),
          const SizedBox(width: 8),
          Expanded(
              child: StatTile(
                  label: 'Đã giao',
                  value: armory.deliveredRedemptions,
                  icon: HvpIcons.checks))
        ]),
        const SizedBox(height: 8),
        HvpCard(
            child: Text(
                'Tồn kho: ${armory.totalStock} quà · hết hàng: ${armory.outOfStockRewards}',
                style: context.txt.bodySmall)),
        const SizedBox(height: 8),
        HvpCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
              Text('LỊCH SỬ ĐỔI QUÀ', style: context.txt.label),
              const SizedBox(height: 8),
              if (armory.history.isEmpty)
                Text('Chưa có lượt đổi quà trong kỳ.',
                    style: context.txt.bodySmall)
              else
                for (final item in armory.history)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                                child: Text(item.rewardName,
                                    style: context.txt.body)),
                            Text('${item.count} · ${item.status}',
                                style: context.txt.caption)
                          ]))
            ]))
      ]);
}
