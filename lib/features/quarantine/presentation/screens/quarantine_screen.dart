import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/exception_records_dialog.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../../overview/providers/overview_providers.dart';

class QuarantineScreen extends ConsumerWidget {
  const QuarantineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(overviewDashboardProvider);
    final palette = AppPalette.of(context);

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
                          'Quarantine queue',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Protected operator view of malformed, duplicate, or orphan source records.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: palette.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () => ref.invalidate(overviewDashboardProvider),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: palette.infoSurface,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: palette.infoBorder),
                ),
                child: Text(
                  'Read-only preview: replay and resolution mutations require a deployed server-side RPC enforcing tenant-scoped RLS.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.text),
                ),
              ),
              const SizedBox(height: 16),
              summaryAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (error, stack) => const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Quarantine data is unavailable. Check the Supabase connection and reporting permissions.',
                    ),
                  ),
                ),
                data: (summary) {
                  final rows = summary.criticalExceptions
                      .where((e) => e.category == 'Orphan or conflict')
                      .toList(growable: false);
                  if (rows.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('No open quarantined records.'),
                      ),
                    );
                  }
                  return Card(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Source key')),
                          DataColumn(label: Text('Source system')),
                          DataColumn(label: Text('Reason code')),
                          DataColumn(label: Text('Detail')),
                          DataColumn(label: Text('Status')),
                        ],
                        rows: [
                          for (final item in rows)
                            DataRow(
                              onSelectChanged: (_) =>
                                  showExceptionRecordsDialog(
                                    context,
                                    item,
                                    currencyCode: summary.currencyCode,
                                  ),
                              cells: [
                                DataCell(
                                  Text(item.orderId ?? item.exceptionId),
                                ),
                                DataCell(
                                  Text(
                                    _sourceField(item, 'source_system') ?? '—',
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    _sourceField(item, 'reason_code') ?? '—',
                                  ),
                                ),
                                DataCell(
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 380,
                                    ),
                                    child: Text(
                                      _sourceField(item, 'reason_detail') ??
                                          'Click row to inspect retained payload',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                const DataCell(
                                  StatusBadge(
                                    label: 'OPEN',
                                    tone: StatusTone.warning,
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

String? _sourceField(dynamic item, String key) {
  final details = item.recordDetails;
  if (details is! Map) return null;
  final src = details['source_record'];
  if (src is! Map) return null;
  final val = src[key];
  return val?.toString();
}
