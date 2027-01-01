import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../data/operations_repository.dart';
import '../domain/operations_models.dart';

final operationsRepositoryProvider = Provider<OperationsRepository>(
  (ref) => SupabaseOperationsRepository(ref.watch(supabaseDatasourceProvider)),
);

final quarantineRecordsProvider = FutureProvider<List<QuarantineRecord>>(
  (ref) => ref.watch(operationsRepositoryProvider).listQuarantineRecords(),
);

final auditLogsProvider = FutureProvider<List<AuditLogEntry>>(
  (ref) => ref.watch(operationsRepositoryProvider).listAuditLogs(),
);
