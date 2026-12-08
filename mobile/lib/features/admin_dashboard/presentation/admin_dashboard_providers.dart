import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_providers.dart';
import '../data/admin_dashboard_repository_impl.dart';
import '../domain/dashboard_summary.dart';

final adminDashboardRepositoryProvider = Provider<AdminDashboardRepository>(
    (ref) => AdminDashboardRepositoryImpl(ref.watch(apiClientProvider)));
final dashboardPeriodProvider = StateProvider<String>((ref) => 'MONTH');
final dashboardBranchProvider = StateProvider<String?>((ref) => null);
final adminDashboardProvider = FutureProvider.autoDispose<DashboardSummary>(
    (ref) => ref.watch(adminDashboardRepositoryProvider).summary(
        period: ref.watch(dashboardPeriodProvider),
        branchId: ref.watch(dashboardBranchProvider)));

final dashboardRiskListProvider = FutureProvider.autoDispose
    .family<List<DashboardRisk>, ({String? branchId, String? query})>(
        (ref, filter) => ref
            .watch(adminDashboardRepositoryProvider)
            .riskMembers(query: filter.query, branchId: filter.branchId));
