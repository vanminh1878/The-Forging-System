import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/branch/branch_providers.dart';
import '../../../core/design/hvp_context.dart';
import '../../../core/design/hvp_icons.dart';
import '../../../core/design/rank_palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_body.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/hvp_button.dart';
import '../../../core/widgets/hvp_card.dart';
import '../../../core/widgets/hvp_filter_chip.dart';
import '../../../core/widgets/hvp_sub_nav.dart';
import '../../../core/widgets/redemption_status_chip.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../domain/dashboard_summary.dart';
import 'admin_dashboard_providers.dart';
import 'attendance_warning.dart';
import 'dashboard_risk_list_screen.dart';
import 'renewal_severity.dart';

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
  int _lastTab = 0;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this)
      ..addListener(() {
        if (_tabs.index != _lastTab) {
          _lastTab = _tabs.index;
          if (_lastTab == 1) ref.invalidate(adminDashboardProvider);
        }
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
    final branchIds = ref.watch(dashboardBranchesProvider);
    final branches = ref.watch(branchesProvider).valueOrNull ?? const [];
    final dashboard = ref.watch(adminDashboardProvider);
    final overview = ref.watch(dashboardOverviewProvider);
    return AsyncBody<DashboardSummary>(
      value: dashboard,
      skipError: true,
      onRetry: () => ref.invalidate(adminDashboardProvider),
      builder: (_, data) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(adminDashboardProvider);
          ref.invalidate(dashboardOverviewProvider);
          await Future.wait(<Future<DashboardSummary>>[
            ref.read(adminDashboardProvider.future),
            ref.read(dashboardOverviewProvider.future),
          ]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
          children: <Widget>[
            if (overview.isLoading || overview.hasError || !overview.hasValue)
              _ReportState(
                  loading: overview.isLoading,
                  onRetry: () => ref.invalidate(dashboardOverviewProvider))
            else
              _Hero(
                  data: overview.requireValue,
                  name: ref.watch(authControllerProvider).user?.fullName,
                  onRisk: () => Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute<void>(
                          builder: (_) => DashboardRiskListScreen(
                              branchId: branchId, branchIds: branchIds)))),
            const SizedBox(height: 16),
            Align(
                alignment: Alignment.centerLeft,
                child: HvpFilterChip(
                  label: branchIds.isEmpty
                      ? 'Tất cả chi nhánh'
                      : '${branches.where((b) => b.id == branchIds.first).map((b) => b.name).firstOrNull ?? 'Chi nhánh'}${branchIds.length > 1 ? ' …' : ''}',
                  icon: HvpIcons.storefront,
                  selected: branchIds.isNotEmpty,
                  onSelected: () async {
                    final selected = List<String>.of(branchIds);
                    final result = await showDialog<List<String>>(
                        context: context,
                        builder: (context) => StatefulBuilder(
                            builder: (context, update) => AlertDialog(
                                  title: const Text('Chọn chi nhánh'),
                                  content: SizedBox(
                                      width: double.maxFinite,
                                      child:
                                          ListView(shrinkWrap: true, children: [
                                        for (final branch in branches)
                                          CheckboxListTile(
                                              title: Text(
                                                  '${branch.code} – ${branch.name}'),
                                              value:
                                                  selected.contains(branch.id),
                                              onChanged: (checked) =>
                                                  update(() {
                                                    if (checked == true) {
                                                      selected.add(branch.id);
                                                    } else {
                                                      selected
                                                          .remove(branch.id);
                                                    }
                                                  })),
                                      ])),
                                  actions: [
                                    TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('Hủy')),
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, <String>[]),
                                        child: const Text('Tất cả')),
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, selected),
                                        child: const Text('Xong'))
                                  ],
                                )));
                    if (mounted && result != null) {
                      ref.read(dashboardBranchProvider.notifier).state = null;
                      ref.read(dashboardBranchesProvider.notifier).state =
                          result;
                    }
                  },
                )),
            const SizedBox(height: 12),
            if (overview.isLoading || overview.hasError || !overview.hasValue)
              _ReportState(
                  loading: overview.isLoading,
                  onRetry: () => ref.invalidate(dashboardOverviewProvider))
            else
              _TodoPanel(
                  data: overview.requireValue,
                  onRisk: () => Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute<void>(
                          builder: (_) => DashboardRiskListScreen(
                              branchId: branchId, branchIds: branchIds)))),
            const SizedBox(height: 16),
            Text('BIỂU ĐỒ & SỐ LIỆU', style: context.txt.label),
            Text(
                'Kỳ: ${ref.watch(dashboardDateProvider) ?? (period == 'DAY' ? 'hôm nay' : period == 'WEEK' ? 'tuần này' : 'tháng này')} · Hạng, streak và số dư là trạng thái hiện tại.',
                style: context.txt.caption),
            const SizedBox(height: 6),
            SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: <Widget>[
                  HvpFilterChip(
                      label: 'Tháng này',
                      icon: HvpIcons.monthView,
                      selected: period == 'MONTH' &&
                          ref.watch(dashboardDateProvider) == null,
                      onSelected: () {
                        ref.read(dashboardChartMonthProvider.notifier).state =
                            null;
                        ref.read(dashboardDateProvider.notifier).state = null;
                        ref.read(dashboardPeriodProvider.notifier).state =
                            'MONTH';
                      }),
                  const SizedBox(width: 8),
                  HvpFilterChip(
                      label: 'Hôm nay',
                      icon: HvpIcons.calendarCheck,
                      selected: period == 'DAY' &&
                          ref.watch(dashboardDateProvider) == null,
                      onSelected: () {
                        ref.read(dashboardChartMonthProvider.notifier).state =
                            null;
                        ref.read(dashboardDateProvider.notifier).state = null;
                        ref.read(dashboardPeriodProvider.notifier).state =
                            'DAY';
                      }),
                  const SizedBox(width: 8),
                  HvpFilterChip(
                      label: 'Chọn tháng',
                      icon: HvpIcons.monthView,
                      selected: period == 'MONTH' &&
                          ref.watch(dashboardDateProvider) != null,
                      onSelected: () async {
                        final now = DateTime.now();
                        final selected = await showDatePicker(
                            context: context,
                            firstDate: DateTime(2000),
                            lastDate: now,
                            initialDate: now,
                            helpText: 'Chọn một ngày trong tháng báo cáo');
                        if (!mounted || selected == null) return;
                        ref.read(dashboardChartMonthProvider.notifier).state =
                            null;
                        ref.read(dashboardDateProvider.notifier).state =
                            '${selected.year.toString().padLeft(4, '0')}-${selected.month.toString().padLeft(2, '0')}-01';
                        ref.read(dashboardPeriodProvider.notifier).state =
                            'MONTH';
                      }),
                  const SizedBox(width: 8),
                  HvpFilterChip(
                      label: 'Chọn ngày',
                      icon: HvpIcons.calendarCheck,
                      selected: period == 'DAY' &&
                          ref.watch(dashboardDateProvider) != null,
                      onSelected: () async {
                        final now = DateTime.now();
                        final selected = await showDatePicker(
                            context: context,
                            firstDate: DateTime(2000),
                            lastDate: now,
                            initialDate: now);
                        if (!mounted || selected == null) return;
                        ref.read(dashboardChartMonthProvider.notifier).state =
                            null;
                        ref.read(dashboardDateProvider.notifier).state =
                            '${selected.year.toString().padLeft(4, '0')}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}';
                        ref.read(dashboardPeriodProvider.notifier).state =
                            'DAY';
                      }),
                  const SizedBox(width: 8),
                  HvpFilterChip(
                      label: 'Tuần này',
                      icon: HvpIcons.weekView,
                      selected: period == 'WEEK',
                      onSelected: () {
                        ref.read(dashboardChartMonthProvider.notifier).state =
                            null;
                        ref.read(dashboardDateProvider.notifier).state = null;
                        ref.read(dashboardPeriodProvider.notifier).state =
                            'WEEK';
                      }),
                ])),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: HvpSubNav.height,
              child: HvpSubNav(
                controller: _tabs,
                horizontalPadding: 0,
                items: const <HvpSubNavItem>[
                  HvpSubNavItem(label: 'Đi học', icon: HvpIcons.chart),
                  HvpSubNavItem(
                      label: 'Gia hạn & giữ chân', icon: HvpIcons.ticket),
                  HvpSubNavItem(label: 'Điểm & hạng', icon: HvpIcons.medal),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (_tabs.index == 0) ...<Widget>[
              _Activity(
                  data: data.activity,
                  challenges: data.challenges,
                  loading: dashboard.isLoading,
                  error: dashboard.hasError,
                  onRetry: () => ref.invalidate(adminDashboardProvider)),
            ] else if (_tabs.index == 1) ...<Widget>[
              if (dashboard.isLoading || dashboard.hasError)
                _ReportState(
                    loading: dashboard.isLoading,
                    onRetry: () => ref.invalidate(adminDashboardProvider))
              else ...<Widget>[
                _Retention(
                    retention: data.retention,
                    goal: data.weeklyGoal,
                    activity: data.activity),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: context.hvp.surface,
                      foregroundColor: context.hvp.textPrimary,
                      side: BorderSide(color: context.hvp.border),
                      shape: const RoundedRectangleBorder(),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Text(
                        'Xem ${data.riskCount} học viên có thể không gia hạn ›',
                        textAlign: TextAlign.center,
                        style: context.txt.titleS),
                    onPressed: () => Navigator.of(context, rootNavigator: true)
                        .push(MaterialPageRoute<void>(
                      builder: (_) => DashboardRiskListScreen(
                          branchId: branchId, branchIds: branchIds),
                    )),
                  ),
                ),
              ],
            ] else ...<Widget>[
              if (dashboard.isLoading || dashboard.hasError)
                _ReportState(
                    loading: dashboard.isLoading,
                    onRetry: () => ref.invalidate(adminDashboardProvider))
              else ...<Widget>[
                _RanksAndMarks(ranks: data.rankDistribution, marks: data.marks),
                const SizedBox(height: 20),
                _Armory(armory: data.armory),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _TodoPanel extends StatelessWidget {
  const _TodoPanel({required this.data, required this.onRisk});
  final DashboardSummary data;
  final VoidCallback onRisk;

  @override
  Widget build(BuildContext context) => HvpCard(
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(spacing: 12, runSpacing: 4, children: <Widget>[
                Text('VIỆC CẦN XỬ LÝ', style: context.txt.label),
                Text('CHẠM ĐỂ MỞ', style: context.txt.caption),
              ]),
              const SizedBox(height: 14),
              _TodoRow(
                  icon: HvpIcons.users,
                  title: 'Thành viên',
                  subtitle: 'Có thể không gia hạn',
                  count: data.riskCount,
                  onTap: onRisk),
              const SizedBox(height: 10),
              _TodoRow(
                  icon: HvpIcons.ticket,
                  title: 'Yêu cầu gia hạn',
                  subtitle: 'Yêu cầu đang chờ xử lý',
                  count: data.pendingRenewals,
                  onTap: () => context.push(AdminPaths.renewalRequests)),
              const SizedBox(height: 10),
              _TodoRow(
                  icon: HvpIcons.gift,
                  title: 'Đơn quà chờ giao',
                  subtitle: 'Đơn chờ duyệt hoặc sẵn sàng nhận',
                  count: data.armory.pendingRedemptions,
                  onTap: () => context.push(AdminPaths.armoryHistory)),
            ]),
      );
}

class _TodoRow extends StatelessWidget {
  const _TodoRow(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.count,
      required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: context.hvp.surfaceHigh,
        shape: RoundedRectangleBorder(
            side: BorderSide(color: context.hvp.borderStrong),
            borderRadius: BorderRadius.circular(4)),
        child: InkWell(
            onTap: onTap,
            child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(children: <Widget>[
                  Icon(icon, color: context.hvp.gold),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                        Text(title, style: context.txt.titleS),
                        Text(subtitle, style: context.txt.caption),
                      ])),
                  const SizedBox(width: 8),
                  AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      child: Container(
                        key: ValueKey(count),
                        constraints:
                            const BoxConstraints(minWidth: 32, minHeight: 32),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                            color: context.hvp.red, shape: BoxShape.circle),
                        alignment: Alignment.center,
                        child: Text('$count',
                            style: context.txt.bodySmall
                                .copyWith(color: context.hvp.onRed)),
                      )),
                ]))),
      );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.data, required this.onRisk, this.name});
  final DashboardSummary data;
  final VoidCallback onRisk;
  final String? name;
  @override
  Widget build(BuildContext context) => HvpCard(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
            Text('TỔNG QUAN HOẠT ĐỘNG', style: context.txt.label),
            const SizedBox(height: 5),
            Text(
                name != null && name!.trim().isNotEmpty
                    ? 'Xin chào, ${name!.trim()} 👋'
                    : 'Xin chào 👋',
                style: context.txt.titleL),
            const SizedBox(height: 8),
            Text('Đây là bức tranh hoạt động của phòng tập.',
                style: context.txt.bodySmall),
            const SizedBox(height: 16),
            IntrinsicHeight(
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                  Expanded(
                      child: _HeroMetric(
                          value: '${data.activity.weeklyActiveRate}%',
                          label: 'đi tập tuần này')),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _HeroMetric(
                          value: '${data.challenges.completionRate}%',
                          label: 'hoàn thành challenge tháng này')),
                  const SizedBox(width: 8),
                  Expanded(
                      child: InkWell(
                          onTap: onRisk,
                          child: _HeroMetric(
                              value: '${data.riskCount}',
                              label: 'nguy cơ không gia hạn ›')))
                ])),
          ]));
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      color: context.hvp.surfaceHigh,
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(value,
                style: context.txt.titleL.copyWith(color: context.hvp.gold)),
            const SizedBox(height: 5),
            Text(label, style: context.txt.caption)
          ]));
}

class _Activity extends StatelessWidget {
  const _Activity(
      {required this.data,
      required this.challenges,
      required this.loading,
      required this.error,
      required this.onRetry});
  final DashboardActivity data;
  final DashboardChallenges challenges;
  final bool loading;
  final bool error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        _AttendanceChart(
            series: data.attendanceSeries,
            monthlySeries: data.monthlyAttendanceSeries),
        const SizedBox(height: 12),
        if (loading || error)
          _ReportState(loading: loading, onRetry: onRetry)
        else ...<Widget>[
          const SectionHeader(
              title: 'Hoạt động học viên', icon: HvpIcons.chart),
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
          HvpCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                _MetricRow(
                    label: 'Tỷ lệ đi tập trong kỳ',
                    value: '${data.attendanceRate}%'),
                const Divider(height: 1),
                _MetricRow(
                    label: 'TB buổi mỗi học viên',
                    value: data.averageSessionsPerMember.toStringAsFixed(1)),
                const Divider(height: 1),
                _MetricRow(
                    label: 'Hoàn thành challenge',
                    value: '${challenges.completionRate}%'),
              ])),
        ],
      ]);
}

class _ReportState extends StatelessWidget {
  const _ReportState({required this.loading, required this.onRetry});
  final bool loading;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => HvpCard(
        child: SizedBox(
          width: double.infinity,
          child: loading
              ? const Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  CircularProgressIndicator(),
                  SizedBox(height: 8),
                  Text('Đang tải số liệu…'),
                ])
              : TextButton(
                  onPressed: onRetry,
                  child: const Text('Không tải được số liệu · Thử lại')),
        ),
      );
}

class _AttendanceChart extends ConsumerStatefulWidget {
  const _AttendanceChart({required this.series, required this.monthlySeries});
  final List<DashboardAttendancePoint> series;
  final List<DashboardAttendancePoint> monthlySeries;

  @override
  ConsumerState<_AttendanceChart> createState() => _AttendanceChartState();
}

class _AttendanceChartState extends ConsumerState<_AttendanceChart> {
  final ScrollController _scroll = ScrollController();
  bool _monthly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  @override
  void didUpdateWidget(covariant _AttendanceChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.series, widget.series)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final points = _monthly ? widget.monthlySeries : widget.series;
    final dashboard = ref.watch(adminDashboardProvider);
    final max = points.fold(
        0,
        (value, point) => value > attendanceChartCount(point, monthly: _monthly)
            ? value
            : attendanceChartCount(point, monthly: _monthly));
    return HvpCard(
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'HỌC VIÊN ĐI HỌC',
                    style: context.txt.titleM.copyWith(fontSize: 14),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          HvpFilterChip(
                            label: 'Theo ngày',
                            icon: HvpIcons.calendarCheck,
                            selected: !_monthly,
                            onSelected: () => setState(() => _monthly = false),
                          ),
                          const SizedBox(width: 6),
                          HvpFilterChip(
                            label: 'Theo tháng',
                            icon: HvpIcons.monthView,
                            selected: _monthly,
                            onSelected: () => setState(() => _monthly = true),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (!_monthly) ...<Widget>[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: <Widget>[
                  for (var month = 1; month <= 12; month++)
                    if (int.parse((ref.watch(dashboardDateProvider) ??
                                    DateTime.now().toIso8601String())
                                .substring(0, 4)) <
                            DateTime.now().year ||
                        month <= DateTime.now().month)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: HvpFilterChip(
                          label: 'Th $month',
                          icon: HvpIcons.monthView,
                          selected: (ref.watch(dashboardChartMonthProvider) ??
                                  (ref.watch(dashboardDateProvider) ??
                                          DateTime.now().toIso8601String())
                                      .substring(0, 7))
                              .endsWith('-${month.toString().padLeft(2, '0')}'),
                          onSelected: () {
                            final year = (ref.read(dashboardDateProvider) ??
                                    DateTime.now().toIso8601String())
                                .substring(0, 4);
                            ref
                                    .read(dashboardChartMonthProvider.notifier)
                                    .state =
                                '$year-${month.toString().padLeft(2, '0')}';
                          },
                        ),
                      ),
                ]),
              ),
              const SizedBox(height: 16),
            ],
            ref.watch(dashboardClassesProvider).when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => TextButton(
                      onPressed: () => ref.invalidate(dashboardClassesProvider),
                      child: const Text('Không tải được lớp · Thử lại')),
                  data: (classes) => DropdownButtonFormField<String>(
                    initialValue: ref.watch(dashboardClassProvider) ?? '',
                    decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: 'Lớp học (chỉ áp dụng cho biểu đồ)'),
                    isExpanded: true,
                    items: <DropdownMenuItem<String>>[
                      const DropdownMenuItem(
                          value: '', child: Text('Tất cả lớp')),
                      if (ref.watch(dashboardClassProvider) != null &&
                          !classes.any((item) =>
                              item.id == ref.watch(dashboardClassProvider)))
                        DropdownMenuItem(
                            value: ref.watch(dashboardClassProvider),
                            child: const Text('Lớp không còn trong danh sách')),
                      for (final item in classes)
                        DropdownMenuItem(
                            value: item.id,
                            child: Text(item.name,
                                overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (value) => ref
                        .read(dashboardClassProvider.notifier)
                        .state = value == null || value.isEmpty ? null : value,
                  ),
                ),
            const SizedBox(height: 8),
            Text(
                _monthly
                    ? (points.any((point) => point.uniqueMembers == null)
                        ? 'Lượt điểm danh theo tháng (API chưa hỗ trợ số học viên duy nhất).'
                        : 'Số học viên khác nhau đi tập theo tháng; tháng tương lai chưa có dữ liệu.')
                    : (points.any((point) => point.uniqueMembers == null)
                        ? 'Lượt check-in theo ngày (API chưa hỗ trợ số học viên duy nhất).'
                        : 'Số học viên khác nhau được Coach xác nhận theo ngày.'),
                style: context.txt.bodySmall),
            Text(
                'Kỳ hiện tại chỉ tính học viên thuộc sĩ số hiện tại. Đỏ: đi tập không quá 1/3 sĩ số; dữ liệu cũ hoặc chưa có buổi tập không cảnh báo.',
                style: context.txt.caption),
            const SizedBox(height: 14),
            if (dashboard.isLoading)
              const SizedBox(
                height: 144,
                child: Center(
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Đang tải biểu đồ đi học…'),
                    ])),
              )
            else if (dashboard.hasError)
              SizedBox(
                height: 144,
                child: Center(
                    child: TextButton(
                  onPressed: () => ref.invalidate(adminDashboardProvider),
                  child: const Text('Không tải được biểu đồ · Thử lại'),
                )),
              )
            else if (points.isEmpty)
              const EmptyState(
                  icon: HvpIcons.chart, title: 'Chưa có dữ liệu điểm danh')
            else if (_monthly)
              SizedBox(
                height: 144,
                child: SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 420,
                    child: Column(children: <Widget>[
                      Expanded(
                          child: Semantics(
                        label: points
                            .map((point) =>
                                'Tháng ${point.day.substring(5, 7)}: ${attendanceChartCount(point, monthly: true)} ${point.uniqueMembers == null ? 'lượt' : 'học viên'}${attendanceWarning(point, monthly: true) ? ', cảnh báo không quá một phần ba sĩ số' : ''}')
                            .join(', '),
                        child: CustomPaint(
                            size: Size.infinite,
                            painter: _MonthlyChartPainter(
                                points: points,
                                color: context.hvp.gold,
                                warningColor: context.hvp.red)),
                      )),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            for (final month in <String>[
                              'T1',
                              'T4',
                              'T7',
                              'T10',
                              'T12'
                            ])
                              Text(month, style: context.txt.caption),
                          ]),
                    ]),
                  ),
                ),
              )
            else
              SizedBox(
                height: 144,
                child: SingleChildScrollView(
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        for (final point in points)
                          SizedBox(
                            width: 60,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 2),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: <Widget>[
                                  Semantics(
                                    label:
                                        '${point.day}: ${attendanceChartCount(point, monthly: false)} ${point.uniqueMembers == null ? 'lượt' : 'học viên'}${attendanceWarning(point, monthly: false) ? ', cảnh báo không quá một phần ba sĩ số' : ''}',
                                    child: Text(
                                        '${attendanceChartCount(point, monthly: false)}',
                                        style: context.txt.caption.copyWith(
                                            color: attendanceWarning(point,
                                                    monthly: false)
                                                ? context.hvp.red
                                                : null)),
                                  ),
                                  const SizedBox(height: 4),
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.bottomCenter,
                                      child: FractionallySizedBox(
                                        heightFactor: max == 0
                                            ? 0
                                            : attendanceChartCount(point,
                                                    monthly: false) /
                                                max,
                                        widthFactor: .72,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: attendanceWarning(point,
                                                    monthly: false)
                                                ? context.hvp.red
                                                : context.hvp.gold,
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
                    )),
              ),
            if (!dashboard.isLoading &&
                !dashboard.hasError &&
                !_monthly &&
                points.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              _MetricRow(
                  label: 'Trung bình mỗi ngày',
                  value:
                      '${(points.fold<int>(0, (sum, point) => sum + attendanceChartCount(point, monthly: false)) / points.length).toStringAsFixed(1)} ${points.any((point) => point.uniqueMembers == null) ? 'lượt' : 'học viên'}'),
            ],
          ]),
    );
  }
}

class _MonthlyChartPainter extends CustomPainter {
  const _MonthlyChartPainter(
      {required this.points, required this.color, required this.warningColor});
  final List<DashboardAttendancePoint> points;
  final Color color;
  final Color warningColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final max = points.fold<int>(
        0,
        (value, point) => attendanceChartCount(point, monthly: true) > value
            ? attendanceChartCount(point, monthly: true)
            : value);
    final line = Path();
    for (var index = 0; index < points.length; index++) {
      final x =
          points.length == 1 ? 0.0 : size.width * index / (points.length - 1);
      final y = size.height -
          (max == 0
              ? 0
              : attendanceChartCount(points[index], monthly: true) /
                  max *
                  (size.height - 6));
      if (index == 0) {
        line.moveTo(x, y);
      } else {
        line.lineTo(x, y);
      }
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: .15));
    canvas.drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    for (var index = 0; index < points.length; index++) {
      if (!attendanceWarning(points[index], monthly: true)) continue;
      final x =
          points.length == 1 ? 0.0 : size.width * index / (points.length - 1);
      final y = size.height -
          (max == 0
              ? 0
              : attendanceChartCount(points[index], monthly: true) /
                  max *
                  (size.height - 6));
      canvas.drawCircle(Offset(x, y.clamp(3.0, size.height - 3.0)), 3,
          Paint()..color = warningColor);
    }
  }

  @override
  bool shouldRepaint(covariant _MonthlyChartPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.color != color ||
      oldDelegate.warningColor != warningColor;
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
                Text('HỌC VIÊN THEO HẠNG', style: context.txt.titleM),
                Text('Ảnh chụp hiện tại, không phụ thuộc kỳ.',
                    style: context.txt.caption),
                const SizedBox(height: 10),
                for (final rank in ranks)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(children: <Widget>[
                        SizedBox(
                            width: 38,
                            child: Text(
                                rank.order >= 1 &&
                                        rank.order <= kRomanNumerals.length
                                    ? kRomanNumerals[rank.order - 1]
                                    : '${rank.order}',
                                style: context.txt.mono)),
                        Expanded(
                            child: TweenAnimationBuilder<double>(
                                key: ValueKey('rank-${rank.order}'),
                                tween: Tween<double>(
                                    begin: 0,
                                    end: max == 0 ? 0 : rank.count / max),
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 800),
                                curve: Curves.easeOut,
                                builder: (context, value, _) =>
                                    LinearProgressIndicator(
                                        semanticsLabel:
                                            '${rank.name}, ${rank.count} học viên',
                                        color: context.hvp.gold,
                                        backgroundColor:
                                            context.hvp.surfaceHighest,
                                        value: value,
                                        minHeight: 7))),
                        const SizedBox(width: 10),
                        Text('${rank.count}', style: context.txt.mono)
                      ]))
              ])),
          const SizedBox(height: 12),
          HvpCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                Text('HVP MARKS & CHI PHÍ QUÀ', style: context.txt.titleM),
                const SizedBox(height: 6),
                Text(
                    'Marks là điểm đổi quà. Số phát và đổi được tính trong kỳ đã chọn.',
                    style: context.txt.bodySmall),
                const SizedBox(height: 8),
                _MetricRow(
                    label: 'Marks đã phát cho học viên',
                    value: formatInt(marks.issued)),
                const Divider(height: 1),
                _MetricRow(
                    label: 'Marks đã đổi lấy quà',
                    value: formatInt(marks.redeemed)),
                const Divider(height: 1),
                _MetricRow(
                    label: 'Marks học viên còn đang giữ',
                    value: formatInt(marks.circulating)),
                const Divider(height: 1),
                _MetricRow(
                    label: marks.giftCostUnknownCount > 0
                        ? 'Giá vốn đã biết (VNĐ)'
                        : 'Chi phí quà đã giao (VNĐ)',
                    value: marks.giftCostVnd == null
                        ? 'Chưa xác định'
                        : '${marks.giftCostVnd!.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')} đ'),
                if (marks.giftCostUnknownCount > 0)
                  Text(
                      '${marks.giftCostUnknownCount} đơn chưa có giá vốn lịch sử',
                      style: context.txt.caption),
              ]))
        ]);
  }
}

class _Retention extends StatelessWidget {
  const _Retention(
      {required this.retention, required this.goal, required this.activity});
  final DashboardRetention retention;
  final DashboardWeeklyGoal goal;
  final DashboardActivity activity;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        const SectionHeader(title: 'Gia hạn & quay lại', icon: HvpIcons.ticket),
        const SizedBox(height: 12),
        _RenewalClassChart(retention: retention),
        const SizedBox(height: 12),
        IntrinsicHeight(
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
              Expanded(
                  child: HvpCard(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                    Text('GIA HẠN · CÓ STREAK', style: context.txt.titleS),
                    const SizedBox(height: 8),
                    Text(
                        retention.withStreakRate == null
                            ? 'Chưa xác định'
                            : '${retention.withStreakRate}%',
                        style: context.txt.titleM),
                  ]))),
              const SizedBox(width: 8),
              Expanded(
                  child: HvpCard(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                    Text('GIA HẠN · KHÔNG STREAK', style: context.txt.titleS),
                    const SizedBox(height: 8),
                    Text(
                        retention.withoutStreakRate == null
                            ? 'Chưa xác định'
                            : '${retention.withoutStreakRate}%',
                        style: context.txt.titleM),
                  ]))),
            ])),
        if (retention.unknownStreakCount > 0)
          Text(
              '${retention.unknownStreakCount} gói chưa có snapshot streak, không tính vào hai nhóm.',
              style: context.txt.caption),
        const SizedBox(height: 12),
        _RetentionChart(retention: retention),
        if (retention.unknownCompletionCount > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
                '${retention.unknownCompletionCount} gói hết buổi cũ chưa có thời điểm hoàn tất, không thể xếp vào kỳ.',
                style: context.txt.caption),
          ),
        const SizedBox(height: 12),
        HvpCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
              Text('GIỮ NHỊP TẬP', style: context.txt.titleM),
              Text('Mục tiêu tuần và streak là số liệu hiện tại.',
                  style: context.txt.caption),
              const SizedBox(height: 8),
              _MetricRow(label: 'Đạt 3 buổi / tuần', value: '${goal.hitRate}%'),
              const Divider(height: 1),
              _MetricRow(
                  label: 'TB buổi mỗi học viên',
                  value: activity.averageSessionsPerMember.toStringAsFixed(1)),
              const Divider(height: 1),
              _MetricRow(
                  label: 'Streak từ 4 / 8 / 12 tuần',
                  value:
                      '${goal.streakRetention.weeks4}% · ${goal.streakRetention.weeks8}% · ${goal.streakRetention.weeks12}%'),
              const Divider(height: 1),
              _MetricRow(
                  label: 'Quay lại sau ≥14 ngày vắng',
                  value: '${retention.comebackMembers} người'),
            ]))
      ]);
}

class _RenewalClassChart extends ConsumerWidget {
  const _RenewalClassChart({required this.retention});
  final DashboardRetention retention;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedBranches = ref.watch(dashboardBranchesProvider);
    final singleBranch = ref.watch(dashboardBranchProvider);
    final branches = selectedBranches.isNotEmpty
        ? selectedBranches
        : <String>[if (singleBranch != null) singleBranch];
    final directory = ref.watch(dashboardClassesProvider);
    final entries = <String, DashboardRenewalClass>{
      for (final item in retention.classes) item.id: item,
    };
    final available = directory.valueOrNull ?? const [];
    final missing = available
        .where((item) =>
            (branches.isEmpty || branches.contains(item.branchId)) &&
            !entries.containsKey(item.id))
        .toList(growable: false);
    return HvpCard(
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('TỶ LỆ GIA HẠN THEO LỚP', style: context.txt.titleM),
            const SizedBox(height: 6),
            Text('Tỷ lệ gói hết hiệu lực trong kỳ có gói nối tiếp.',
                style: context.txt.bodySmall),
            Text(
                'Màu theo tỷ lệ chưa gia hạn: dưới 20% bình thường · 20–39% cảnh báo · từ 40% nghiêm trọng. Đây không phải dự báo nghỉ tập.',
                style: context.txt.caption),
            const SizedBox(height: 12),
            for (final item in retention.classes)
              _RenewalClassBar(
                  name: item.name,
                  rate: item.rate,
                  total: item.total,
                  renewed: item.renewed),
            for (final item in missing) _RenewalClassBar(name: item.name),
            if (directory.isLoading && available.isEmpty)
              const LinearProgressIndicator()
            else if (directory.hasError)
              TextButton(
                onPressed: () => ref.invalidate(dashboardClassesProvider),
                child: const Text('Không tải được danh sách lớp · Thử lại'),
              )
            else if (entries.isEmpty && missing.isEmpty)
              Text('Không có lớp hoặc dữ liệu phù hợp với bộ lọc.',
                  style: context.txt.bodySmall),
            if (retention.classUnknownPackages > 0)
              Text(
                  '${retention.classUnknownPackages} gói chưa xác định được lớp lịch sử.',
                  style: context.txt.caption),
          ]),
    );
  }
}

class _RenewalClassBar extends StatelessWidget {
  const _RenewalClassBar(
      {required this.name, this.rate, this.total, this.renewed});
  final String name;
  final int? rate;
  final int? total;
  final int? renewed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Semantics(
          label: rate == null
              ? '$name: chưa có dữ liệu'
              : '$name: gia hạn $rate%, $renewed trên $total gói; mức ${switch (renewalSeverity(rate!)) {
                  RenewalSeverity.normal => 'bình thường',
                  RenewalSeverity.warning => 'cảnh báo',
                  RenewalSeverity.critical => 'nghiêm trọng'
                }}',
          child: Row(children: <Widget>[
            Expanded(flex: 4, child: Text(name, style: context.txt.bodySmall)),
            const SizedBox(width: 10),
            Expanded(
                flex: 5,
                child: LinearProgressIndicator(
                  value: rate == null ? 0 : (rate! / 100).clamp(0.0, 1.0),
                  color: rate == null
                      ? context.hvp.borderStrong
                      : renewalSeverityColor(context, renewalSeverity(rate!)),
                  backgroundColor: context.hvp.borderStrong,
                  minHeight: 8,
                )),
            const SizedBox(width: 8),
            SizedBox(
                width: 48,
                child: Text(rate == null ? '—' : '$rate%',
                    textAlign: TextAlign.end, style: context.txt.bodySmall)),
          ]),
        ),
      );
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: <Widget>[
          Expanded(flex: 3, child: Text(label, style: context.txt.bodySmall)),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(value,
                  textAlign: TextAlign.right, style: context.txt.titleS),
            ),
          ),
        ]),
      );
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
            Text('GIA HẠN & GIỮ CHÂN', style: context.txt.titleM),
            const SizedBox(height: 5),
            Text('Tỷ lệ gói hết hiệu lực trong kỳ có gói nối tiếp.',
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

class _Armory extends StatelessWidget {
  const _Armory({required this.armory});
  final DashboardArmory armory;
  @override
  Widget build(BuildContext context) => HvpCard(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
            Text('KHO QUÀ & TỔNG HỢP ĐỔI', style: context.txt.titleM),
            const SizedBox(height: 8),
            _MetricRow(
                label: 'Tồn kho / loại hết hàng',
                value: '${armory.totalStock} / ${armory.outOfStockRewards}'),
            Text('Tồn kho toàn hệ thống.', style: context.txt.caption),
            const Divider(height: 12),
            _MetricRow(
                label: 'Đơn chờ giao / đã giao trong kỳ',
                value:
                    '${armory.pendingRedemptions} / ${armory.deliveredRedemptions}'),
            Text('Đơn chờ giao là số hiện tại.', style: context.txt.caption),
            const Divider(height: 12),
            Text('Tối đa 8 nhóm quà và trạng thái trong kỳ.',
                style: context.txt.bodySmall),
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
                          Text(
                              '${item.count} · ${redemptionStatusLabel(item.status)}',
                              style: context.txt.caption)
                        ])),
            const SizedBox(height: 12),
            HvpButton.secondary(
              label: 'Xem lịch sử đổi quà',
              icon: HvpIcons.gift,
              expand: true,
              onPressed: () => context.push(AdminPaths.armoryHistory),
            ),
          ]));
}
