import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_providers.dart';
import '../../class_admin/domain/class_models.dart';
import '../../class_admin/presentation/class_providers.dart';
import '../data/admin_dashboard_repository_impl.dart';
import '../domain/dashboard_summary.dart';

final adminDashboardRepositoryProvider = Provider<AdminDashboardRepository>(
    (ref) => AdminDashboardRepositoryImpl(ref.watch(apiClientProvider)));
final dashboardPeriodProvider = StateProvider<String>((ref) => 'MONTH');
final dashboardDateProvider = StateProvider<String?>((ref) => null);
final dashboardBranchProvider = StateProvider<String?>((ref) => null);
final dashboardBranchesProvider =
    StateProvider<List<String>>((ref) => const []);
final dashboardClassProvider = StateProvider<String?>((ref) => null);
final dashboardChartMonthProvider = StateProvider<String?>((ref) => null);
final dashboardClassesProvider =
    FutureProvider.autoDispose<List<ClassSummary>>((ref) async {
  final repository = ref.watch(classRepositoryProvider);
  final classes = <ClassSummary>[];
  var page = 1;
  while (true) {
    final result = await repository.list(ClassQuery(page: page, limit: 100));
    classes.addAll(result.items);
    if (!result.hasMore) return classes;
    page++;
  }
});
final adminDashboardProvider = FutureProvider.autoDispose<DashboardSummary>(
    (ref) => ref.watch(adminDashboardRepositoryProvider).summary(
        period: ref.watch(dashboardPeriodProvider),
        date: ref.watch(dashboardDateProvider),
        classId: ref.watch(dashboardClassProvider),
        chartMonth: ref.watch(dashboardChartMonthProvider),
        branchIds: ref.watch(dashboardBranchesProvider),
        branchId: ref.watch(dashboardBranchProvider)));

/// The dashboard hero and work queue use current data, independent of report filters.
final dashboardOverviewProvider = FutureProvider.autoDispose<DashboardSummary>(
    (ref) => ref.watch(adminDashboardRepositoryProvider).summary(
        period: 'MONTH',
        branchIds: ref.watch(dashboardBranchesProvider),
        branchId: ref.watch(dashboardBranchProvider)));

final dashboardRiskListProvider = FutureProvider.autoDispose.family<
        DashboardRiskPage,
        ({String? branchId, String? query, int page, String branches})>(
    (ref, filter) => ref.watch(adminDashboardRepositoryProvider).riskMembers(
        query: filter.query,
        branchId: filter.branchId,
        page: filter.page,
        branchIds:
            filter.branches.isEmpty ? const [] : filter.branches.split(',')));
