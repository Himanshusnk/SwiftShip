import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../../operations/providers/operations_providers.dart';

class AuditLogScreen extends ConsumerWidget {
  const AuditLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(auditLogsProvider);
    final palette = AppPalette.of(context);
    final fmt = DateFormat("d MMM yyyy HH:mm:ss 'UTC'");

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Audit log',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Append-only history of exception actions, quarantine replays, and simulated dirty feeds saved in PostgreSQL.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: palette.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () => ref.invalidate(auditLogsProvider),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              logsAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (error, stack) => const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Audit log is unavailable. Check the Supabase connection and list_audit_logs RPC.',
                    ),
                  ),
                ),
                data: (entries) {
                  if (entries.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No audit entries yet. Click any exception to Approve Dispute, Mark Resolved, or Escalate — or use "Simulate dirty feed" on Overview.',
                        ),
                      ),
                    );
                  }
                  return Card(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Timestamp')),
                          DataColumn(label: Text('Action')),
                          DataColumn(label: Text('Entity')),
                          DataColumn(label: Text('Actor')),
                          DataColumn(label: Text('Details')),
                        ],
                        rows: [
                          for (final entry in entries)
                            DataRow(
                              cells: [
                                DataCell(
                                  Text(
                                    entry.occurredAt == null
                                        ? '—'
                                        : fmt.format(entry.occurredAt!.toUtc()),
                                  ),
                                ),
                                DataCell(
                                  StatusBadge(
                                    label: entry.action
                                        .replaceAll('_', ' ')
                                        .toUpperCase(),
                                    tone: entry.action.contains('failed')
                                        ? StatusTone.critical
                                        : entry.action.contains('resolved')
                                        ? StatusTone.healthy
                                        : StatusTone.neutral,
                                  ),
                                ),
                                DataCell(Text(entry.entityType)),
                                DataCell(Text(entry.actorReference)),
                                DataCell(
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 460,
                                    ),
                                    child: SelectableText(
                                      jsonEncode(entry.metadata),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
