// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:go_router/go_router.dart';

// import '../../../app/route_paths.dart';
// import '../../../core/branch/branch_providers.dart';
// import '../../../core/design/hvp_context.dart';
// import '../../../core/design/hvp_icons.dart';
// import '../../../core/utils/formatters.dart';
// import '../../../core/widgets/async_body.dart';
// import '../../../core/widgets/empty_state.dart';
// import '../../../core/widgets/hvp_button.dart';
// import '../../../core/widgets/hvp_card.dart';
// import '../../../core/widgets/hvp_filter_chip.dart';
// import '../../../core/widgets/hvp_sub_nav.dart';
// import '../../../core/widgets/section_header.dart';
// import '../../../core/widgets/stat_tile.dart';
// import '../../auth/presentation/providers/auth_controller.dart';
// import '../domain/dashboard_summary.dart';
// import 'admin_dashboard_providers.dart';
// import 'dashboard_risk_list_screen.dart';
// import 'risk_reminder_button.dart';
// import 'risk_reason_labels.dart';

// class AdminDashboardScreen extends ConsumerStatefulWidget {
//   const AdminDashboardScreen({super.key});

//   @override
//   ConsumerState<AdminDashboardScreen> createState() =>
//       _AdminDashboardScreenState();
// }

// class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen>
//     with SingleTickerProviderStateMixin {
//   late final TabController _tabs = TabController(length: 3, vsync: this)
//     ..addListener(() {
//       setState(() {});
//     });

//   @override
//   void dispose() {
//     _tabs.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     final period = ref.watch(dashboardPeriodProvider);
//     final branchId = ref.watch(dashboardBranchProvider);
//     final branchIds = ref.watch(dashboardBranchesProvider);
//     final branches = ref.watch(branchesProvider).valueOrNull ?? const [];
//     return AsyncBody<DashboardSummary>(
//       value: ref.watch(adminDashboardProvider),
//       onRetry: () => ref.invalidate(adminDashboardProvider),
//       builder: (_, data) => RefreshIndicator(
//         onRefresh: () async {
//           ref.invalidate(adminDashboardProvider);
//           await ref.read(adminDashboardProvider.future);
//         },
//         child: ListView(
//           physics: const AlwaysScrollableScrollPhysics(),
//           padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
//           children: <Widget>[
//             _Hero(
//                 data: data,
//                 name: ref.watch(authControllerProvider).user?.fullName,
//                 onRisk: () => Navigator.of(context).push(
//                     MaterialPageRoute<void>(
//                         builder: (_) => DashboardRiskListScreen(
//                             branchId: branchId, branchIds: branchIds)))),
//             const SizedBox(height: 16),
//             Align(
//                 alignment: Alignment.centerLeft,
//                 child: HvpFilterChip(
//                   label: branchIds.isEmpty
//                       ? 'Tất cả chi nhánh'
//                       : '${branches.where((b) => b.id == branchIds.first).map((b) => b.name).firstOrNull ?? 'Chi nhánh'}${branchIds.length > 1 ? ' …' : ''}',
//                   icon: HvpIcons.storefront,
//                   selected: branchIds.isNotEmpty,
//                   onSelected: () async {
//                     final selected = List<String>.of(branchIds);
//                     final result = await showDialog<List<String>>(
//                         context: context,
//                         builder: (context) => StatefulBuilder(
//                             builder: (context, update) => AlertDialog(
//                                   title: const Text('Chọn chi nhánh'),
//                                   content: SizedBox(
//                                       width: double.maxFinite,
//                                       child:
//                                           ListView(shrinkWrap: true, children: [
//                                         for (final branch in branches)
//                                           CheckboxListTile(
//                                               title: Text(
//                                                   '${branch.code} – ${branch.name}'),
//                                               value:
//                                                   selected.contains(branch.id),
//                                               onChanged: (checked) =>
//                                                   update(() {
//                                                     if (checked == true) {
//                                                       selected.add(branch.id);
//                                                     } else {
//                                                       selected
//                                                           .remove(branch.id);
//                                                     }
//                                                   })),
//                                       ])),
//                                   actions: [
//                                     TextButton(
//                                         onPressed: () => Navigator.pop(context),
//                                         child: const Text('Hủy')),
//                                     TextButton(
//                                         onPressed: () =>
//                                             Navigator.pop(context, <String>[]),
//                                         child: const Text('Tất cả')),
//                                     TextButton(
//                                         onPressed: () =>
//                                             Navigator.pop(context, selected),
//                                         child: const Text('Xong'))
//                                   ],
//                                 )));
//                     if (mounted && result != null) {
//                       ref.read(dashboardBranchProvider.notifier).state = null;
//                       ref.read(dashboardBranchesProvider.notifier).state =
//                           result;
//                     }
//                   },
//                 )),
//             const SizedBox(height: 12),
//             _TodoPanel(
//                 data: data,
//                 onRisk: () => Navigator.of(context).push(
//                     MaterialPageRoute<void>(
//                         builder: (_) => DashboardRiskListScreen(
//                             branchId: branchId, branchIds: branchIds)))),
//             const SizedBox(height: 16),
//             Text('BIỂU ĐỒ & SỐ LIỆU', style: context.txt.label),
//             Text(
//                 'Kỳ: ${ref.watch(dashboardDateProvider) ?? (period == 'DAY' ? 'hôm nay' : period == 'WEEK' ? 'tuần này' : 'tháng này')} · Hạng, streak và số dư là trạng thái hiện tại.',
//                 style: context.txt.caption),
//             const SizedBox(height: 6),
//             SingleChildScrollView(
//                 scrollDirection: Axis.horizontal,
//                 child: Row(children: <Widget>[
//                   HvpFilterChip(
//                       label: 'Tháng này',
//                       icon: HvpIcons.monthView,
//                       selected: period == 'MONTH' &&
//                           ref.watch(dashboardDateProvider) == null,
//                       onSelected: () {
//                         ref.read(dashboardChartMonthProvider.notifier).state =
//                             null;
//                         ref.read(dashboardDateProvider.notifier).state = null;
//                         ref.read(dashboardPeriodProvider.notifier).state =
//                             'MONTH';
//                       }),
//                   const SizedBox(width: 8),
//                   HvpFilterChip(
//                       label: 'Hôm nay',
//                       icon: HvpIcons.calendarCheck,
//                       selected: period == 'DAY' &&
//                           ref.watch(dashboardDateProvider) == null,
//                       onSelected: () {
//                         ref.read(dashboardChartMonthProvider.notifier).state =
//                             null;
//                         ref.read(dashboardDateProvider.notifier).state = null;
//                         ref.read(dashboardPeriodProvider.notifier).state =
//                             'DAY';
//                       }),
//                   const SizedBox(width: 8),
//                   HvpFilterChip(
//                       label: 'Chọn tháng',
//                       icon: HvpIcons.monthView,
//                       selected: period == 'MONTH' &&
//                           ref.watch(dashboardDateProvider) != null,
//                       onSelected: () async {
//                         final now = DateTime.now();
//                         final selected = await showDatePicker(
//                             context: context,
//                             firstDate: DateTime(2000),
//                             lastDate: now,
//                             initialDate: now,
//                             helpText: 'Chọn một ngày trong tháng báo cáo');
//                         if (!mounted || selected == null) return;
//                         ref.read(dashboardChartMonthProvider.notifier).state =
//                             null;
//                         ref.read(dashboardDateProvider.notifier).state =
//                             '${selected.year.toString().padLeft(4, '0')}-${selected.month.toString().padLeft(2, '0')}-01';
//                         ref.read(dashboardPeriodProvider.notifier).state =
//                             'MONTH';
//                       }),
//                   const SizedBox(width: 8),
//                   HvpFilterChip(
//                       label: 'Chọn ngày',
//                       icon: HvpIcons.calendarCheck,
//                       selected: period == 'DAY' &&
//                           ref.watch(dashboardDateProvider) != null,
//                       onSelected: () async {
//                         final now = DateTime.now();
//                         final selected = await showDatePicker(
//                             context: context,
//                             firstDate: DateTime(2000),
//                             lastDate: now,
//                             initialDate: now);
//                         if (!mounted || selected == null) return;
//                         ref.read(dashboardChartMonthProvider.notifier).state =
//                             null;
//                         ref.read(dashboardDateProvider.notifier).state =
//                             '${selected.year.toString().padLeft(4, '0')}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}';
//                         ref.read(dashboardPeriodProvider.notifier).state =
//                             'DAY';
//                       }),
//                   const SizedBox(width: 8),
//                   HvpFilterChip(
//                       label: 'Tuần này',
//                       icon: HvpIcons.weekView,
//                       selected: period == 'WEEK',
//                       onSelected: () {
//                         ref.read(dashboardChartMonthProvider.notifier).state =
//                             null;
//                         ref.read(dashboardDateProvider.notifier).state = null;
//                         ref.read(dashboardPeriodProvider.notifier).state =
//                             'WEEK';
//                       }),
//                 ])),
//             const SizedBox(height: 16),
//             SizedBox(
//               width: double.infinity,
//               height: HvpSubNav.height,
//               child: HvpSubNav(
//                 controller: _tabs,
//                 horizontalPadding: 0,
//                 items: const <HvpSubNavItem>[
//                   HvpSubNavItem(label: 'Đi học', icon: HvpIcons.chart),
//                   HvpSubNavItem(label: 'Gia hạn & giữ chân', icon: HvpIcons.ticket),
//                   HvpSubNavItem(label: 'Điểm & hạng', icon: HvpIcons.medal),
//                 ],
//               ),
//             ),
//             const SizedBox(height: 8),
//             if (_tabs.index == 0) ...<Widget>[
//               _Activity(data: data.activity, challenges: data.challenges),
//             ] else if (_tabs.index == 1) ...<Widget>[
//               _Retention(
//                   retention: data.retention,
//                   goal: data.weeklyGoal,
//                   activity: data.activity),
//               const SizedBox(height: 20),
//               _Risks(
//                 risks: data.risks,
//                 branchId: branchId,
//                 branchIds: branchIds,
//                 onViewAll: () =>
//                     Navigator.of(context).push(MaterialPageRoute<void>(
//                   builder: (_) => DashboardRiskListScreen(
//                       branchId: branchId, branchIds: branchIds),
//                 )),
//               ),
//             ] else ...<Widget>[
//               _RanksAndMarks(ranks: data.rankDistribution, marks: data.marks),
//               const SizedBox(height: 20),
//               _Armory(armory: data.armory),
//             ],
//           ],
//         ),
//       ),
//     );
//   }
// }

// class _TodoPanel extends StatelessWidget {
//   const _TodoPanel({required this.data, required this.onRisk});
//   final DashboardSummary data;
//   final VoidCallback onRisk;

//   @override
//   Widget build(BuildContext context) => HvpCard(
//         child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: <Widget>[
//               Wrap(spacing: 12, runSpacing: 4, children: <Widget>[
//                 Text('VIỆC CẦN XỬ LÝ', style: context.txt.label),
//                 Text('CHẠM ĐỂ MỞ', style: context.txt.caption),
//               ]),
//               const SizedBox(height: 14),
//               _TodoRow(
//                   icon: HvpIcons.users,
//                   title: 'Thành viên',
//                   subtitle: 'Có thể không gia hạn',
//                   count: data.riskCount,
//                   onTap: onRisk),
//               const SizedBox(height: 10),
//               _TodoRow(
//                   icon: HvpIcons.ticket,
//                   title: 'Yêu cầu gia hạn',
//                   subtitle: 'Yêu cầu đang chờ xử lý',
//                   count: data.pendingRenewals,
//                   onTap: () => context.push(AdminPaths.renewalRequests)),
//               const SizedBox(height: 10),
//               _TodoRow(
//                   icon: HvpIcons.gift,
//                   title: 'Đơn quà chờ giao',
//                   subtitle: 'Đơn chờ duyệt hoặc sẵn sàng nhận',
//                   count: data.armory.pendingRedemptions,
//                   onTap: () => context.push(AdminPaths.armoryHistory)),
//             ]),
//       );
// }

// class _TodoRow extends StatelessWidget {
//   const _TodoRow(
//       {required this.icon,
//       required this.title,
//       required this.subtitle,
//       required this.count,
//       required this.onTap});
//   final IconData icon;
//   final String title;
//   final String subtitle;
//   final int count;
//   final VoidCallback onTap;

//   @override
//   Widget build(BuildContext context) => Material(
//         color: context.hvp.surfaceHigh,
//         shape: RoundedRectangleBorder(
//             side: BorderSide(color: context.hvp.borderStrong),
//             borderRadius: BorderRadius.circular(4)),
//         child: InkWell(
//             onTap: onTap,
//             child: Padding(
//                 padding:
//                     const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
//                 child: Row(children: <Widget>[
//                   Icon(icon, color: context.hvp.gold),
//                   const SizedBox(width: 12),
//                   Expanded(
//                       child: Column(
//                           crossAxisAlignment: CrossAxisAlignment.start,
//                           children: <Widget>[
//                         Text(title, style: context.txt.titleS),
//                         Text(subtitle, style: context.txt.caption),
//                       ])),
//                   const SizedBox(width: 8),
//                   AnimatedSwitcher(
//                       duration: MediaQuery.disableAnimationsOf(context)
//                           ? Duration.zero
//                           : const Duration(milliseconds: 250),
//                       child: Container(
//                         key: ValueKey(count),
//                         constraints:
//                             const BoxConstraints(minWidth: 32, minHeight: 32),
//                         padding: const EdgeInsets.all(6),
//                         decoration: BoxDecoration(
//                             color: context.hvp.red, shape: BoxShape.circle),
//                         alignment: Alignment.center,
//                         child: Text('$count',
//                             style: context.txt.bodySmall
//                                 .copyWith(color: context.hvp.onRed)),
//                       )),
//                 ]))),
//       );
// }

// class _Hero extends StatelessWidget {
//   const _Hero({required this.data, required this.onRisk, this.name});
//   final DashboardSummary data;
//   final VoidCallback onRisk;
//   final String? name;
//   @override
//   Widget build(BuildContext context) => HvpCard(
//       highlighted: true,
//       child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: <Widget>[
//             Text('TỔNG QUAN', style: context.txt.caption),
//             Text(
//                 name != null && name!.trim().isNotEmpty
//                     ? 'Xin chào, ${name!.trim()}'
//                     : 'Xin chào',
//                 style: context.txt.titleL),
//             Text('Bức tranh hoạt động', style: context.txt.titleM),
//             const SizedBox(height: 4),
//             Text('Theo dõi học viên, giữ chân và vận hành phòng tập.',
//                 style: context.txt.bodySmall),
//             const SizedBox(height: 14),
//             IntrinsicHeight(
//                 child: Row(
//                     crossAxisAlignment: CrossAxisAlignment.stretch,
//                     children: <Widget>[
//                   Expanded(
//                       child: _HeroMetric(
//                           value: '${data.activity.weeklyActiveRate}%',
//                           label: 'đi tập tuần này')),
//                   Expanded(
//                       child: _HeroMetric(
//                           value: '${data.challenges.completionRate}%',
//                           label: 'hoàn thành challenge')),
//                   Expanded(
//                       child: InkWell(
//                           onTap: onRisk,
//                           child: _HeroMetric(
//                               value: '${data.riskCount}',
//                               label: 'nguy cơ không gia hạn ›')))
//                 ])),
//           ]));
// }

// class _HeroMetric extends StatelessWidget {
//   const _HeroMetric({required this.value, required this.label});
//   final String value;
//   final String label;
//   @override
//   Widget build(BuildContext context) => Container(
//       padding: const EdgeInsets.all(8),
//       color: context.hvp.surfaceHigh,
//       child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: <Widget>[
//             Text(value, style: context.txt.titleM),
//             Text(label, style: context.txt.caption, maxLines: 2)
//           ]));
// }

// class _Activity extends StatelessWidget {
//   const _Activity({required this.data, required this.challenges});
//   final DashboardActivity data;
//   final DashboardChallenges challenges;
//   @override
//   Widget build(BuildContext context) =>
//       Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
//         _AttendanceChart(
//             series: data.attendanceSeries,
//             monthlySeries: data.monthlyAttendanceSeries),
//         const SizedBox(height: 12),
//         const SectionHeader(title: 'Hoạt động học viên', icon: HvpIcons.chart),
//         const SizedBox(height: 8),
//         Row(children: <Widget>[
//           Expanded(
//               child: StatTile(
//                   label: 'Học viên active',
//                   value: data.activeMembers,
//                   icon: HvpIcons.users)),
//           const SizedBox(width: 8),
//           Expanded(
//               child: StatTile(
//                   label: 'Đã đi tập',
//                   value: data.attendedMembers,
//                   unit: 'người',
//                   icon: HvpIcons.calendarCheck))
//         ]),
//         const SizedBox(height: 8),
//         HvpCard(
//             child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: <Widget>[
//               _MetricRow(
//                   label: 'Tỷ lệ đi tập trong kỳ',
//                   value: '${data.attendanceRate}%'),
//               const Divider(height: 1),
//               _MetricRow(
//                   label: 'TB buổi mỗi học viên',
//                   value: data.averageSessionsPerMember.toStringAsFixed(1)),
//               const Divider(height: 1),
//               _MetricRow(
//                   label: 'Hoàn thành challenge',
//                   value: '${challenges.completionRate}%'),
//             ]))
//       ]);
// }

// class _AttendanceChart extends ConsumerStatefulWidget {
//   const _AttendanceChart({required this.series, required this.monthlySeries});
//   final List<DashboardAttendancePoint> series;
//   final List<DashboardAttendancePoint> monthlySeries;

//   @override
//   ConsumerState<_AttendanceChart> createState() => _AttendanceChartState();
// }

// class _AttendanceChartState extends ConsumerState<_AttendanceChart> {
//   final ScrollController _scroll = ScrollController();
//   bool _monthly = false;

//   @override
//   void initState() {
//     super.initState();
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
//     });
//   }

//   @override
//   void didUpdateWidget(covariant _AttendanceChart oldWidget) {
//     super.didUpdateWidget(oldWidget);
//     if (!identical(oldWidget.series, widget.series)) {
//       WidgetsBinding.instance.addPostFrameCallback((_) {
//         if (mounted && _scroll.hasClients) {
//           _scroll.jumpTo(_scroll.position.maxScrollExtent);
//         }
//       });
//     }
//   }

//   @override
//   void dispose() {
//     _scroll.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     final points = _monthly ? widget.monthlySeries : widget.series;
//     final max = points.fold(
//         0, (value, point) => value > point.count ? value : point.count);
//     return HvpCard(
//       child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: <Widget>[
//             Row(
//               children: <Widget>[
//                 Expanded(
//                   child: Text(
//                     'HỌC VIÊN ĐI HỌC',
//                     style: context.txt.titleM.copyWith(fontSize: 14),
//                   ),
//                 ),
//                 const SizedBox(width: 6),
//                 Flexible(
//                   flex: 2,
//                   child: Align(
//                     alignment: Alignment.centerRight,
//                     child: FittedBox(
//                       fit: BoxFit.scaleDown,
//                       child: Row(
//                         mainAxisSize: MainAxisSize.min,
//                         children: <Widget>[
//                           HvpFilterChip(
//                             label: 'Theo ngày',
//                             icon: HvpIcons.calendarCheck,
//                             selected: !_monthly,
//                             onSelected: () => setState(() => _monthly = false),
//                           ),
//                           const SizedBox(width: 6),
//                           HvpFilterChip(
//                             label: 'Theo tháng',
//                             icon: HvpIcons.monthView,
//                             selected: _monthly,
//                             onSelected: () => setState(() => _monthly = true),
//                           ),
//                         ],
//                       ),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//             const SizedBox(height: 12),
//             if (!_monthly) ...<Widget>[
//               SingleChildScrollView(
//                 scrollDirection: Axis.horizontal,
//                 child: Row(children: <Widget>[
//                   for (var month = 1; month <= 12; month++)
//                     if (int.parse((ref.watch(dashboardDateProvider) ??
//                                     DateTime.now().toIso8601String())
//                                 .substring(0, 4)) <
//                             DateTime.now().year ||
//                         month <= DateTime.now().month)
//                       Padding(
//                         padding: const EdgeInsets.only(right: 6),
//                         child: HvpFilterChip(
//                           label: 'Th $month',
//                           icon: HvpIcons.monthView,
//                           selected: (ref.watch(dashboardChartMonthProvider) ??
//                                   (ref.watch(dashboardDateProvider) ??
//                                           DateTime.now().toIso8601String())
//                                       .substring(0, 7))
//                               .endsWith('-${month.toString().padLeft(2, '0')}'),
//                           onSelected: () {
//                             final year = (ref.read(dashboardDateProvider) ??
//                                     DateTime.now().toIso8601String())
//                                 .substring(0, 4);
//                             ref
//                                     .read(dashboardChartMonthProvider.notifier)
//                                     .state =
//                                 '$year-${month.toString().padLeft(2, '0')}';
//                           },
//                         ),
//                       ),
//                 ]),
//               ),
//               const SizedBox(height: 16),
//             ],
//             ref.watch(dashboardClassesProvider).when(
//                   loading: () => const LinearProgressIndicator(),
//                   error: (_, __) => TextButton(
//                       onPressed: () => ref.invalidate(dashboardClassesProvider),
//                       child: const Text('Không tải được lớp · Thử lại')),
//                   data: (classes) => DropdownButtonFormField<String>(
//                     initialValue: ref.watch(dashboardClassProvider) ?? '',
//                     decoration: const InputDecoration(
//                         border: OutlineInputBorder(),
//                         labelText: 'Lớp học (chỉ áp dụng cho biểu đồ)'),
//                     isExpanded: true,
//                     items: <DropdownMenuItem<String>>[
//                       const DropdownMenuItem(
//                           value: '', child: Text('Tất cả lớp')),
//                       if (ref.watch(dashboardClassProvider) != null &&
//                           !classes.any((item) =>
//                               item.id == ref.watch(dashboardClassProvider)))
//                         DropdownMenuItem(
//                             value: ref.watch(dashboardClassProvider),
//                             child: const Text('Lớp không còn trong danh sách')),
//                       for (final item in classes)
//                         DropdownMenuItem(
//                             value: item.id,
//                             child: Text(item.name,
//                                 overflow: TextOverflow.ellipsis)),
//                     ],
//                     onChanged: (value) => ref
//                         .read(dashboardClassProvider.notifier)
//                         .state = value == null || value.isEmpty ? null : value,
//                   ),
//                 ),
//             const SizedBox(height: 8),
//             Text(
//                 _monthly
//                     ? 'Lượt điểm danh theo tháng trong năm đã chọn; tháng tương lai chưa có dữ liệu.'
//                     : 'Số lượt check-in được Coach xác nhận trong kỳ.',
//                 style: context.txt.bodySmall),
//             const SizedBox(height: 14),
//             if (points.isEmpty)
//               const EmptyState(
//                   icon: HvpIcons.chart, title: 'Chưa có dữ liệu điểm danh')
//             else if (_monthly)
//               SizedBox(
//                 height: 144,
//                 child: SingleChildScrollView(
//                   controller: _scroll,
//                   scrollDirection: Axis.horizontal,
//                   child: SizedBox(
//                     width: 420,
//                     child: Column(children: <Widget>[
//                       Expanded(
//                           child: Semantics(
//                         label: points
//                             .map((point) =>
//                                 'Tháng ${point.day.substring(5, 7)}: ${point.count} lượt')
//                             .join(', '),
//                         child: CustomPaint(
//                             size: Size.infinite,
//                             painter: _MonthlyChartPainter(
//                                 points: points, color: context.hvp.gold)),
//                       )),
//                       Row(
//                           mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                           children: <Widget>[
//                             for (final month in <String>[
//                               'T1',
//                               'T4',
//                               'T7',
//                               'T10',
//                               'T12'
//                             ])
//                               Text(month, style: context.txt.caption),
//                           ]),
//                     ]),
//                   ),
//                 ),
//               )
//             else
//               SizedBox(
//                 height: 144,
//                 child: SingleChildScrollView(
//                     controller: _scroll,
//                     scrollDirection: Axis.horizontal,
//                     child: Row(
//                       crossAxisAlignment: CrossAxisAlignment.end,
//                       children: <Widget>[
//                         for (final point in points)
//                           SizedBox(
//                             width: 60,
//                             child: Padding(
//                               padding:
//                                   const EdgeInsets.symmetric(horizontal: 2),
//                               child: Column(
//                                 mainAxisAlignment: MainAxisAlignment.end,
//                                 children: <Widget>[
//                                   Text('${point.count}',
//                                       style: context.txt.caption),
//                                   const SizedBox(height: 4),
//                                   Expanded(
//                                     child: Align(
//                                       alignment: Alignment.bottomCenter,
//                                       child: FractionallySizedBox(
//                                         heightFactor:
//                                             max == 0 ? 0 : point.count / max,
//                                         widthFactor: .72,
//                                         child: DecoratedBox(
//                                           decoration: BoxDecoration(
//                                             color: context.hvp.gold,
//                                             borderRadius:
//                                                 const BorderRadius.vertical(
//                                                     top: Radius.circular(3)),
//                                           ),
//                                         ),
//                                       ),
//                                     ),
//                                   ),
//                                   const SizedBox(height: 5),
//                                   Text(point.day.substring(8),
//                                       style: context.txt.caption),
//                                 ],
//                               ),
//                             ),
//                           ),
//                       ],
//                     )),
//               ),
//             if (!_monthly && points.isNotEmpty) ...<Widget>[
//               const SizedBox(height: 8),
//               _MetricRow(
//                   label: 'Trung bình mỗi ngày',
//                   value:
//                       '${(points.fold<int>(0, (sum, point) => sum + point.count) / points.length).toStringAsFixed(1)} lượt'),
//             ],
//           ]),
//     );
//   }
// }

// class _MonthlyChartPainter extends CustomPainter {
//   const _MonthlyChartPainter({required this.points, required this.color});
//   final List<DashboardAttendancePoint> points;
//   final Color color;

//   @override
//   void paint(Canvas canvas, Size size) {
//     if (points.isEmpty) return;
//     final max = points.fold<int>(
//         0, (value, point) => point.count > value ? point.count : value);
//     final line = Path();
//     for (var index = 0; index < points.length; index++) {
//       final x =
//           points.length == 1 ? 0.0 : size.width * index / (points.length - 1);
//       final y = size.height -
//           (max == 0 ? 0 : points[index].count / max * (size.height - 6));
//       if (index == 0) {
//         line.moveTo(x, y);
//       } else {
//         line.lineTo(x, y);
//       }
//     }
//     final fill = Path.from(line)
//       ..lineTo(size.width, size.height)
//       ..lineTo(0, size.height)
//       ..close();
//     canvas.drawPath(fill, Paint()..color = color.withValues(alpha: .15));
//     canvas.drawPath(
//         line,
//         Paint()
//           ..color = color
//           ..style = PaintingStyle.stroke
//           ..strokeWidth = 2);
//   }

//   @override
//   bool shouldRepaint(covariant _MonthlyChartPainter oldDelegate) =>
//       oldDelegate.points != points || oldDelegate.color != color;
// }

// class _RanksAndMarks extends StatelessWidget {
//   const _RanksAndMarks({required this.ranks, required this.marks});
//   final List<DashboardRank> ranks;
//   final DashboardMarks marks;
//   @override
//   Widget build(BuildContext context) {
//     final max =
//         ranks.fold(0, (value, item) => value > item.count ? value : item.count);
//     return Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: <Widget>[
//           const SectionHeader(title: 'Hạng & HVP Marks', icon: HvpIcons.medal),
//           const SizedBox(height: 8),
//           HvpCard(
//               child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: <Widget>[
//                 Text('PHÂN BỐ HẠNG', style: context.txt.label),
//                 Text('Ảnh chụp hiện tại, không phụ thuộc kỳ.',
//                     style: context.txt.caption),
//                 const SizedBox(height: 10),
//                 for (final rank in ranks)
//                   Padding(
//                       padding: const EdgeInsets.only(bottom: 7),
//                       child: Row(children: <Widget>[
//                         SizedBox(
//                             width: 28,
//                             child:
//                                 Text('${rank.order}', style: context.txt.mono)),
//                         Expanded(
//                             child: TweenAnimationBuilder<double>(
//                                 tween: Tween<double>(
//                                     begin: 0,
//                                     end: max == 0 ? 0 : rank.count / max),
//                                 duration:
//                                     MediaQuery.disableAnimationsOf(context)
//                                         ? Duration.zero
//                                         : const Duration(milliseconds: 600),
//                                 builder: (context, value, _) =>
//                                     LinearProgressIndicator(
//                                         value: value, minHeight: 7))),
//                         const SizedBox(width: 10),
//                         Text('${rank.count}', style: context.txt.mono)
//                       ]))
//               ])),
//           const SizedBox(height: 8),
//           HvpCard(
//               child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: <Widget>[
//                 Text('HVP MARKS & CHI PHÍ QUÀ', style: context.txt.label),
//                 const SizedBox(height: 6),
//                 Text(
//                     'Marks là điểm đổi quà. Số phát và đổi được tính trong kỳ đã chọn.',
//                     style: context.txt.bodySmall),
//                 const SizedBox(height: 8),
//                 _MetricRow(
//                     label: 'Marks đã phát cho học viên',
//                     value: formatInt(marks.issued)),
//                 _MetricRow(
//                     label: 'Marks đã đổi lấy quà',
//                     value: formatInt(marks.redeemed)),
//                 _MetricRow(
//                     label: 'Marks học viên còn đang giữ',
//                     value: formatInt(marks.circulating)),
//                 _MetricRow(
//                     label: marks.giftCostUnknownCount > 0
//                         ? 'Giá vốn đã biết (VNĐ)'
//                         : 'Chi phí quà đã giao (VNĐ)',
//                     value: marks.giftCostVnd == null
//                         ? 'Chưa xác định'
//                         : '${marks.giftCostVnd!.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')} đ'),
//                 if (marks.giftCostUnknownCount > 0)
//                   Text(
//                       '${marks.giftCostUnknownCount} đơn chưa có giá vốn lịch sử',
//                       style: context.txt.caption),
//               ]))
//         ]);
//   }
// }

// class _Retention extends StatelessWidget {
//   const _Retention(
//       {required this.retention, required this.goal, required this.activity});
//   final DashboardRetention retention;
//   final DashboardWeeklyGoal goal;
//   final DashboardActivity activity;
//   @override
//   Widget build(BuildContext context) =>
//       Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
//         const SectionHeader(title: 'Gia hạn & quay lại', icon: HvpIcons.ticket),
//         const SizedBox(height: 8),
//         HvpCard(
//             child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: <Widget>[
//               Text('TỶ LỆ GIA HẠN THEO LỚP', style: context.txt.label),
//               const SizedBox(height: 8),
//               if (retention.classes.isEmpty)
//                 Text('Chưa có dữ liệu lớp phù hợp trong kỳ.',
//                     style: context.txt.bodySmall)
//               else
//                 for (final item in retention.classes)
//                   Padding(
//                       padding: const EdgeInsets.symmetric(vertical: 6),
//                       child: Row(children: <Widget>[
//                         Expanded(
//                             flex: 3,
//                             child:
//                                 Text(item.name, style: context.txt.bodySmall)),
//                         const SizedBox(width: 8),
//                         Expanded(
//                             flex: 2,
//                             child: LinearProgressIndicator(
//                                 value: item.rate / 100)),
//                         const SizedBox(width: 8),
//                         Text('${item.rate}%', style: context.txt.bodySmall),
//                       ])),
//               if (retention.classUnknownPackages > 0)
//                 Text(
//                     '${retention.classUnknownPackages} gói chưa xác định được lớp lịch sử.',
//                     style: context.txt.caption),
//             ])),
//         const SizedBox(height: 8),
//         Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
//           Expanded(
//               child: HvpCard(
//                   child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: <Widget>[
//                 Text('GIA HẠN · CÓ STREAK', style: context.txt.label),
//                 const SizedBox(height: 8),
//                 Text(
//                     retention.withStreakRate == null
//                         ? 'Chưa xác định'
//                         : '${retention.withStreakRate}%',
//                     style: context.txt.bodySmall),
//               ]))),
//           const SizedBox(width: 8),
//           Expanded(
//               child: HvpCard(
//                   child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: <Widget>[
//                 Text('GIA HẠN · KHÔNG STREAK', style: context.txt.label),
//                 const SizedBox(height: 8),
//                 Text(
//                     retention.withoutStreakRate == null
//                         ? 'Chưa xác định'
//                         : '${retention.withoutStreakRate}%',
//                     style: context.txt.bodySmall),
//               ]))),
//         ]),
//         if (retention.unknownStreakCount > 0)
//           Text(
//               '${retention.unknownStreakCount} gói chưa có snapshot streak, không tính vào hai nhóm.',
//               style: context.txt.caption),
//         const SizedBox(height: 8),
//         _RetentionChart(retention: retention),
//         if (retention.unknownCompletionCount > 0)
//           Padding(
//             padding: const EdgeInsets.symmetric(vertical: 8),
//             child: Text(
//                 '${retention.unknownCompletionCount} gói hết buổi cũ chưa có thời điểm hoàn tất, không thể xếp vào kỳ.',
//                 style: context.txt.caption),
//           ),
//         HvpCard(
//             child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: <Widget>[
//               Text('GIỮ NHỊP TẬP', style: context.txt.label),
//               Text('Mục tiêu tuần và streak là số liệu hiện tại.',
//                   style: context.txt.caption),
//               const SizedBox(height: 8),
//               _MetricRow(label: 'Đạt 3 buổi / tuần', value: '${goal.hitRate}%'),
//               _MetricRow(
//                   label: 'TB buổi mỗi học viên',
//                   value: activity.averageSessionsPerMember.toStringAsFixed(1)),
//               _MetricRow(
//                   label: 'Streak từ 4 / 8 / 12 tuần',
//                   value:
//                       '${goal.streakRetention.weeks4}% · ${goal.streakRetention.weeks8}% · ${goal.streakRetention.weeks12}%'),
//               _MetricRow(
//                   label: 'Quay lại sau ≥14 ngày vắng',
//                   value: '${retention.comebackMembers} người'),
//             ]))
//       ]);
// }

// class _MetricRow extends StatelessWidget {
//   const _MetricRow({required this.label, required this.value});
//   final String label;
//   final String value;

//   @override
//   Widget build(BuildContext context) => Padding(
//         padding: const EdgeInsets.symmetric(vertical: 6),
//         child: Row(children: <Widget>[
//           Expanded(flex: 3, child: Text(label, style: context.txt.bodySmall)),
//           const SizedBox(width: 8),
//           Expanded(
//             flex: 2,
//             child: Align(
//               alignment: Alignment.centerRight,
//               child: Text(value,
//                   textAlign: TextAlign.right, style: context.txt.titleS),
//             ),
//           ),
//         ]),
//       );
// }

// class _RetentionChart extends StatelessWidget {
//   const _RetentionChart({required this.retention});
//   final DashboardRetention retention;

//   @override
//   Widget build(BuildContext context) {
//     final total =
//         retention.renewalRequests == 0 ? 1 : retention.renewalRequests;
//     final renewedRatio =
//         (retention.renewalsCompleted / total).clamp(0, 1).toDouble();
//     return HvpCard(
//       child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: <Widget>[
//             Text('GIA HẠN & GIỮ CHÂN', style: context.txt.label),
//             const SizedBox(height: 5),
//             Text('Tỷ lệ gói hết hiệu lực trong kỳ có gói nối tiếp.',
//                 style: context.txt.bodySmall),
//             const SizedBox(height: 12),
//             LinearProgressIndicator(value: renewedRatio, minHeight: 10),
//             const SizedBox(height: 8),
//             Row(
//                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                 children: <Widget>[
//                   Text('${retention.renewalsCompleted} hoàn tất',
//                       style: context.txt.body),
//                   Text('${(renewedRatio * 100).round()}%',
//                       style: context.txt.titleS),
//                 ]),
//           ]),
//     );
//   }
// }

// class _Risks extends ConsumerWidget {
//   const _Risks(
//       {required this.risks,
//       required this.branchId,
//       required this.branchIds,
//       required this.onViewAll});
//   final List<DashboardRisk> risks;
//   final String? branchId;
//   final List<String> branchIds;
//   final VoidCallback onViewAll;
//   @override
//   Widget build(BuildContext context, WidgetRef ref) =>
//       Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
//         const SectionHeader(
//             title: 'Nguy cơ không gia hạn', icon: HvpIcons.warning),
//         const SizedBox(height: 8),
//         if (risks.isEmpty)
//           const EmptyState(
//               icon: HvpIcons.checkCircle, title: 'Chưa có học viên cần nhắc')
//         else
//           for (final risk in risks.take(3))
//             Padding(
//                 padding: const EdgeInsets.only(bottom: 8),
//                 child: HvpCard(
//                     accent: context.hvp.red,
//                     child: Column(
//                         crossAxisAlignment: CrossAxisAlignment.start,
//                         children: <Widget>[
//                           Text(risk.fullName, style: context.txt.titleS),
//                           if (risk.membershipName != null)
//                             Text('${risk.membershipName} · Đang hoạt động',
//                                 style: context.txt.caption),
//                           const SizedBox(height: 4),
//                           RiskReasonLabels(reasons: risk.reasons),
//                           const SizedBox(height: 10),
//                           RiskReminderButton(
//                               memberId: risk.memberId,
//                               branchId: branchId,
//                               branchIds: branchIds)
//                         ]))),
//         if (risks.isNotEmpty) ...<Widget>[
//           const SizedBox(height: 4),
//           HvpButton.secondary(
//               label: 'Xem tất cả học viên',
//               icon: HvpIcons.search,
//               onPressed: onViewAll),
//         ]
//       ]);
// }

// class _Armory extends StatelessWidget {
//   const _Armory({required this.armory});
//   final DashboardArmory armory;
//   @override
//   Widget build(BuildContext context) =>
//       Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
//         const SectionHeader(
//             title: 'Kho quà & lịch sử đổi', icon: HvpIcons.gift),
//         const SizedBox(height: 8),
//         Row(children: <Widget>[
//           Expanded(
//               child: StatTile(
//                   label: 'Chờ giao',
//                   value: armory.pendingRedemptions,
//                   icon: HvpIcons.handover)),
//           const SizedBox(width: 8),
//           Expanded(
//               child: StatTile(
//                   label: 'Đã giao',
//                   value: armory.deliveredRedemptions,
//                   icon: HvpIcons.checks))
//         ]),
//         const SizedBox(height: 8),
//         HvpCard(
//             child: Text(
//                 'Tồn kho toàn hệ thống: ${armory.totalStock} quà · hết hàng: ${armory.outOfStockRewards}',
//                 style: context.txt.bodySmall)),
//         const SizedBox(height: 8),
//         HvpCard(
//             child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: <Widget>[
//               Text('TỔNG HỢP ĐỔI QUÀ', style: context.txt.label),
//               const SizedBox(height: 8),
//               Text('Tối đa 8 nhóm quà và trạng thái trong kỳ.',
//                   style: context.txt.bodySmall),
//               const SizedBox(height: 8),
//               if (armory.history.isEmpty)
//                 Text('Chưa có lượt đổi quà trong kỳ.',
//                     style: context.txt.bodySmall)
//               else
//                 for (final item in armory.history)
//                   Padding(
//                       padding: const EdgeInsets.only(bottom: 6),
//                       child: Row(
//                           mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                           children: <Widget>[
//                             Expanded(
//                                 child: Text(item.rewardName,
//                                     style: context.txt.body)),
//                             Text('${item.count} · ${item.status}',
//                                 style: context.txt.caption)
//                           ])),
//               const SizedBox(height: 12),
//               HvpButton.secondary(
//                 label: 'Xem lịch sử đổi quà',
//                 icon: HvpIcons.gift,
//                 onPressed: () => context.push(AdminPaths.armoryHistory),
//               ),
//             ]))
//       ]);
// }
