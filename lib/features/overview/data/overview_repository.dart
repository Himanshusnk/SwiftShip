import '../../../core/errors/app_exception.dart';
import '../../../data/datasources/supabase_datasource.dart';
import '../domain/dashboard_summary.dart';
import 'demo_operational_dataset.dart';

abstract interface class OverviewRepository {
  Future<DashboardSummary> loadDashboard();
}

class SupabaseOverviewRepository implements OverviewRepository {
  const SupabaseOverviewRepository(this._datasource);

  final SupabaseDatasource _datasource;

  @override
  Future<DashboardSummary> loadDashboard() async {
    try {
      final response = await _datasource.client.rpc('overview_dashboard');
      if (response is! Map) {
        throw const DataAccessException(
          'The overview reporting contract returned an unexpected response.',
        );
      }
      return DashboardSummary.fromJson(Map<String, dynamic>.from(response));
    } on ConfigurationException {
      // Keep the local sample available when this build has no Supabase config.
      return DemoOperationalDataset.summary;
    }
  }
}
