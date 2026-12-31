import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../domain/reconciliation_dashboard.dart';

final reconciliationDashboardProvider = FutureProvider<ReconciliationDashboard>(
  (ref) async {
    final response = await ref
        .watch(supabaseDatasourceProvider)
        .client
        .rpc('reconciliation_dashboard');
    if (response is! Map) {
      throw const FormatException('Invalid reconciliation response.');
    }
    return ReconciliationDashboard.fromJson(
      Map<String, dynamic>.from(response),
    );
  },
);
