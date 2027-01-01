import 'dart:convert';

class QuarantineRecord {
  const QuarantineRecord({
    required this.id,
    required this.rawIngestionRecordId,
    required this.sourceRecordKey,
    required this.sourceSystem,
    required this.reasonCode,
    required this.reasonDetail,
    required this.resolutionStatus,
    required this.resolvedAt,
    required this.createdAt,
    required this.payload,
  });

  final String id;
  final String? rawIngestionRecordId;
  final String sourceRecordKey;
  final String sourceSystem;
  final String reasonCode;
  final String reasonDetail;
  final String resolutionStatus;
  final DateTime? resolvedAt;
  final DateTime? createdAt;
  final Map<String, dynamic> payload;

  bool get isOpen => resolutionStatus == 'open';

  String get prettyPayload =>
      const JsonEncoder.withIndent('  ').convert(payload);

  factory QuarantineRecord.fromJson(Map<String, dynamic> json) =>
      QuarantineRecord(
        id: '${json['id'] ?? ''}',
        rawIngestionRecordId: json['raw_ingestion_record_id']?.toString(),
        sourceRecordKey: '${json['source_record_key'] ?? ''}',
        sourceSystem: '${json['source_system'] ?? 'unknown'}',
        reasonCode: '${json['reason_code'] ?? 'unknown'}',
        reasonDetail: '${json['reason_detail'] ?? ''}',
        resolutionStatus: '${json['resolution_status'] ?? 'open'}',
        resolvedAt: DateTime.tryParse('${json['resolved_at'] ?? ''}'),
        createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
        payload: json['payload'] is Map
            ? Map<String, dynamic>.from(json['payload'] as Map)
            : const {},
      );
}

class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.actorReference,
    required this.action,
    required this.entityType,
    required this.entityId,
    required this.occurredAt,
    required this.metadata,
  });

  final String id;
  final String actorReference;
  final String action;
  final String entityType;
  final String? entityId;
  final DateTime? occurredAt;
  final Map<String, dynamic> metadata;

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) => AuditLogEntry(
    id: '${json['id'] ?? ''}',
    actorReference: '${json['actor_reference'] ?? 'system'}',
    action: '${json['action'] ?? ''}',
    entityType: '${json['entity_type'] ?? ''}',
    entityId: json['entity_id']?.toString(),
    occurredAt: DateTime.tryParse('${json['occurred_at'] ?? ''}'),
    metadata: json['metadata'] is Map
        ? Map<String, dynamic>.from(json['metadata'] as Map)
        : const {},
  );
}

class ReplayResult {
  const ReplayResult({
    required this.ok,
    required this.status,
    required this.message,
    this.reasonCode,
  });

  final bool ok;
  final String status;
  final String message;
  final String? reasonCode;

  factory ReplayResult.fromJson(Map<String, dynamic> json) => ReplayResult(
    ok: json['ok'] == true,
    status: '${json['status'] ?? 'open'}',
    message: '${json['message'] ?? ''}',
    reasonCode: json['reason_code']?.toString(),
  );
}

class SimulationResult {
  const SimulationResult({
    required this.ok,
    required this.batchKey,
    required this.normalizedOrderId,
    required this.renamedColumn,
    required this.duplicatesIgnored,
    required this.quarantinedCount,
  });

  final bool ok;
  final String batchKey;
  final String normalizedOrderId;
  final String renamedColumn;
  final int duplicatesIgnored;
  final int quarantinedCount;

  factory SimulationResult.fromJson(Map<String, dynamic> json) =>
      SimulationResult(
        ok: json['ok'] == true,
        batchKey: '${json['batch_key'] ?? ''}',
        normalizedOrderId: '${json['normalized_order_id'] ?? ''}',
        renamedColumn: '${json['renamed_column'] ?? ''}',
        duplicatesIgnored: (json['duplicates_ignored'] as num?)?.toInt() ?? 0,
        quarantinedCount: (json['quarantined_count'] as num?)?.toInt() ?? 0,
      );
}
