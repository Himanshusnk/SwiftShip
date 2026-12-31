import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_handler.dart';
import '../../../data/datasources/supabase_datasource.dart';
import '../domain/dashboard_summary.dart';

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
    } on Object catch (error) {
      throw ErrorHandler.from(error);
    }
  }
}
