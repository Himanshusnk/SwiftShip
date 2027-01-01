import '../../../core/errors/app_exception.dart';
import '../../../data/datasources/supabase_datasource.dart';
import '../../overview/data/demo_operational_dataset.dart';
import '../domain/reconciliation_dashboard.dart';

abstract interface class ReconciliationRepository {
  Future<ReconciliationDashboard> loadDashboard();
}

class SupabaseReconciliationRepository implements ReconciliationRepository {
  const SupabaseReconciliationRepository(this._datasource);

  final SupabaseDatasource _datasource;

  @override
  Future<ReconciliationDashboard> loadDashboard() async {
    try {
      final response = await _datasource.client.rpc('reconciliation_dashboard');
      if (response is! Map) {
        throw const DataAccessException(
          'The reconciliation reporting contract returned an unexpected response.',
        );
      }
      return ReconciliationDashboard.fromJson(
        Map<String, dynamic>.from(response),
      );
    } on ConfigurationException {
      return DemoOperationalDataset.reconciliation;
    } on AppException {
      rethrow;
    } on Object catch (error) {
      throw DataAccessException(
        'Could not load reconciliation data from Supabase.',
        cause: error,
      );
    }
  }
}
