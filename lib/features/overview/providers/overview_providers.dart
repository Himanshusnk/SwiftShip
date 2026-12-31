import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../data/overview_repository.dart';
import '../domain/dashboard_summary.dart';

final overviewRepositoryProvider = Provider<OverviewRepository>(
  (ref) => SupabaseOverviewRepository(ref.watch(supabaseDatasourceProvider)),
);

final overviewDashboardProvider = FutureProvider<DashboardSummary>(
  (ref) => ref.watch(overviewRepositoryProvider).loadDashboard(),
);
