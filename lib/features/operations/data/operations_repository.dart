import '../../../core/errors/app_exception.dart';
import '../../../data/datasources/supabase_datasource.dart';
import '../domain/operations_models.dart';

abstract interface class OperationsRepository {
  Future<List<QuarantineRecord>> listQuarantineRecords();
  Future<List<AuditLogEntry>> listAuditLogs();
  Future<String> recordExceptionAction({
    required String exceptionKey,
    required String orderId,
    required String category,
    required String action,
    String? note,
  });
  Future<ReplayResult> replayQuarantineRecord({
    required String quarantineId,
    required Map<String, dynamic> payload,
  });
  Future<SimulationResult> simulateDirtyFeed();
}

class SupabaseOperationsRepository implements OperationsRepository {
  const SupabaseOperationsRepository(this._datasource);

  final SupabaseDatasource _datasource;

  @override
  Future<List<QuarantineRecord>> listQuarantineRecords() async {
    try {
      final response = await _datasource.client.rpc('list_quarantine_records');
      if (response is! List) return const [];
      return response
          .whereType<Map>()
          .map(
            (row) => QuarantineRecord.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);
    } on ConfigurationException {
      return _demoQuarantine;
    } on Object catch (error) {
      throw DataAccessException(
        'Could not load quarantine records from Supabase.',
        cause: error,
      );
    }
  }

  @override
  Future<List<AuditLogEntry>> listAuditLogs() async {
    try {
      final response = await _datasource.client.rpc('list_audit_logs');
      if (response is! List) return const [];
      return response
          .whereType<Map>()
          .map((row) => AuditLogEntry.fromJson(Map<String, dynamic>.from(row)))
          .toList(growable: false);
    } on ConfigurationException {
      return const [];
    } on Object catch (error) {
      throw DataAccessException(
        'Could not load audit log entries from Supabase.',
        cause: error,
      );
    }
  }

  @override
  Future<String> recordExceptionAction({
    required String exceptionKey,
    required String orderId,
    required String category,
    required String action,
    String? note,
  }) async {
    try {
      final response = await _datasource.client.rpc(
        'record_exception_action',
        params: {
          'p_exception_key': exceptionKey,
          'p_order_id': orderId,
          'p_category': category,
          'p_action': action,
          'p_note': note,
        },
      );
      if (response is Map && response['status'] != null) {
        return response['status'].toString();
      }
      return action == 'mark_resolved' ? 'resolved' : 'in_review';
    } on AppException {
      rethrow;
    } on Object catch (error) {
      throw DataAccessException(
        'Could not save exception action to Supabase.',
        cause: error,
      );
    }
  }

  @override
  Future<ReplayResult> replayQuarantineRecord({
    required String quarantineId,
    required Map<String, dynamic> payload,
  }) async {
    try {
      final response = await _datasource.client.rpc(
        'replay_quarantine_record',
        params: {'p_quarantine_id': quarantineId, 'p_payload': payload},
      );
      if (response is! Map) {
        throw const DataAccessException('Unexpected replay response.');
      }
      return ReplayResult.fromJson(Map<String, dynamic>.from(response));
    } on AppException {
      rethrow;
    } on Object catch (error) {
      throw DataAccessException(
        'Could not replay quarantine record.',
        cause: error,
      );
    }
  }

  @override
  Future<SimulationResult> simulateDirtyFeed() async {
    try {
      final response = await _datasource.client.rpc('simulate_dirty_feed');
      if (response is! Map) {
        throw const DataAccessException('Unexpected simulation response.');
      }
      return SimulationResult.fromJson(Map<String, dynamic>.from(response));
    } on AppException {
      rethrow;
    } on Object catch (error) {
      throw DataAccessException('Could not simulate dirty feed.', cause: error);
    }
  }
}

final List<QuarantineRecord> _demoQuarantine = [
  QuarantineRecord(
    id: 'demo-q-1',
    rawIngestionRecordId: null,
    sourceRecordKey: 'DEMO-FAULT-1',
    sourceSystem: 'erp_orders',
    reasonCode: 'invalid_date',
    reasonDetail: 'Date uses an unsupported day/month/year format.',
    resolutionStatus: 'open',
    resolvedAt: null,
    createdAt: DateTime.utc(2026, 12, 31),
    payload: const {
      'order_id': 'SS-ORD-001',
      'promised_at': '31/12/2026',
      'fault': 'mixed date format',
    },
  ),
  QuarantineRecord(
    id: 'demo-q-2',
    rawIngestionRecordId: null,
    sourceRecordKey: 'DEMO-FAULT-2',
    sourceSystem: 'erp_orders',
    reasonCode: 'invalid_currency',
    reasonDetail:
        'Currency and amount are not normalized to ISO code and decimal form.',
    resolutionStatus: 'open',
    resolvedAt: null,
    createdAt: DateTime.utc(2026, 12, 31),
    payload: const {
      'order_id': 'SS-ORD-002',
      'currency': r'$USD',
      'amount': '1,234.50',
      'fault': 'mixed currency format',
    },
  ),
];
