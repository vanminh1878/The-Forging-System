import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_providers.dart';
import '../data/home_repository_impl.dart';
import '../domain/home_summary.dart';

final homeRepositoryProvider = Provider<HomeRepository>(
    (ref) => HomeRepositoryImpl(ref.watch(apiClientProvider)));
final homeSummaryProvider = FutureProvider.autoDispose<HomeSummary>(
    (ref) => ref.watch(homeRepositoryProvider).summary());
