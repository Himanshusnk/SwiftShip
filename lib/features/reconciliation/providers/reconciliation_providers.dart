import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../data/reconciliation_repository.dart';
import '../domain/reconciliation_dashboard.dart';

final reconciliationRepositoryProvider = Provider<ReconciliationRepository>(
  (ref) =>
      SupabaseReconciliationRepository(ref.watch(supabaseDatasourceProvider)),
);

final reconciliationDashboardProvider = FutureProvider<ReconciliationDashboard>(
  (ref) => ref.watch(reconciliationRepositoryProvider).loadDashboard(),
);
