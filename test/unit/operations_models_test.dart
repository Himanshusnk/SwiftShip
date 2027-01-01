import 'package:flutter_test/flutter_test.dart';
import 'package:swiftship_control_center/features/operations/domain/operations_models.dart';

void main() {
  test('parses quarantine record and formats JSON payload', () {
    final record = QuarantineRecord.fromJson({
      'id': 'q-1',
      'source_record_key': 'DEMO-FAULT-1',
      'source_system': 'erp_orders',
      'reason_code': 'invalid_date',
      'reason_detail': 'Bad date',
      'resolution_status': 'open',
      'payload': {'order_id': 'SS-ORD-001', 'promised_at': '31/12/2026'},
    });

    expect(record.isOpen, isTrue);
    expect(record.sourceSystem, 'erp_orders');
    expect(record.prettyPayload, contains('SS-ORD-001'));
  });

  test('parses audit log, replay result, and simulation result', () {
    final entry = AuditLogEntry.fromJson({
      'id': 'a-1',
      'actor_reference': 'demo-operator',
      'action': 'approve_dispute',
      'entity_type': 'exception',
      'occurred_at': '2027-01-01T12:00:00Z',
      'metadata': {'order_id': 'SS-ORD-006'},
    });
    expect(entry.action, 'approve_dispute');
    expect(entry.metadata['order_id'], 'SS-ORD-006');

    final replay = ReplayResult.fromJson({
      'ok': true,
      'status': 'resolved',
      'message': 'Normalized.',
    });
    expect(replay.ok, isTrue);

    final sim = SimulationResult.fromJson({
      'ok': true,
      'batch_key': 'sim-batch-1',
      'normalized_order_id': 'SS-SIM-1',
      'renamed_column': 'order_ref -> external_order_id',
      'duplicates_ignored': 1,
      'quarantined_count': 2,
    });
    expect(sim.duplicatesIgnored, 1);
    expect(sim.quarantinedCount, 2);
  });
}
