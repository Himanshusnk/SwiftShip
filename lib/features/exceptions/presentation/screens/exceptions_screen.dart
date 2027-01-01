import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../features/overview/domain/dashboard_summary.dart';
import '../../../../features/overview/providers/overview_providers.dart';
import '../../../../shared/widgets/exception_records_dialog.dart';

class ExceptionsScreen extends ConsumerStatefulWidget {
  const ExceptionsScreen({super.key});

  @override
  ConsumerState<ExceptionsScreen> createState() => _ExceptionsScreenState();
}

class _ExceptionsScreenState extends ConsumerState<ExceptionsScreen> {
  String? _category;
  String? _carrier;
  String? _tier;
  String? _status;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(overviewDashboardProvider);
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
                          'Exceptions',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Investigate shipment, invoice and service-level discrepancies. Click any row to compare source records side by side.',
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
              const SizedBox(height: 20),
              data.when(
                loading: () => const LinearProgressIndicator(),
                error: (error, stack) => const _MessageCard(
                  'Exception data is unavailable. Check the Supabase connection and reporting permissions.',
                ),
                data: (summary) {
                  final values = summary.criticalExceptions
                      .where(
                        (value) =>
                            (_category == null ||
                                value.category == _category) &&
                            (_carrier == null || value.carrier == _carrier) &&
                            (_tier == null || _exceptionTier(value) == _tier) &&
                            (_status == null || value.status == _status),
                      )
                      .toList(growable: false);
                  final tiers =
                      summary.criticalExceptions
                          .map(_exceptionTier)
                          .whereType<String>()
                          .toSet()
                          .toList()
                        ..sort();
                  final hasFilter =
                      _category != null ||
                      _carrier != null ||
                      _tier != null ||
                      _status != null;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (summary.isDemoData) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: palette.warningSurface,
                            border: Border.all(color: palette.warningBorder),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Showing synthetic demo dataset because Supabase environment variables are not configured in this build.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: palette.text),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _filter(
                            'Exception type',
                            _category,
                            summary.criticalExceptions
                                .map((e) => e.category)
                                .toSet()
                                .toList()
                              ..sort(),
                            (v) => setState(() => _category = v),
                          ),
                          _filter(
                            'Carrier',
                            _carrier,
                            summary.criticalExceptions
                                .map((e) => e.carrier)
                                .whereType<String>()
                                .toSet()
                                .toList()
                              ..sort(),
                            (v) => setState(() => _carrier = v),
                          ),
                          _filter(
                            'Customer tier',
                            _tier,
                            tiers,
                            (v) => setState(() => _tier = v),
                          ),
                          _filter(
                            'Status',
                            _status,
                            summary.criticalExceptions
                                .map((e) => e.status)
                                .toSet()
                                .toList()
                              ..sort(),
                            (v) => setState(() => _status = v),
                          ),
                          if (hasFilter)
                            TextButton.icon(
                              onPressed: () => setState(() {
                                _category = null;
                                _carrier = null;
                                _tier = null;
                                _status = null;
                              }),
                              icon: const Icon(Icons.clear, size: 16),
                              label: const Text('Clear'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Card(
                        child: values.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'No exceptions match these filters.',
                                ),
                              )
                            : SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: DataTable(
                                  columns: const [
                                    DataColumn(label: Text('Order / record')),
                                    DataColumn(label: Text('Type')),
                                    DataColumn(label: Text('Carrier')),
                                    DataColumn(label: Text('Tier')),
                                    DataColumn(label: Text('Status')),
                                    DataColumn(label: Text('Financial impact')),
                                    DataColumn(label: Text('Detected')),
                                  ],
                                  rows: [
                                    for (final e in values)
                                      DataRow(
                                        onSelectChanged: (_) =>
                                            showExceptionRecordsDialog(
                                              context,
                                              e,
                                              currencyCode:
                                                  summary.currencyCode,
                                            ),
                                        cells: [
                                          DataCell(
                                            Text(e.orderId ?? e.exceptionId),
                                          ),
                                          DataCell(Text(e.category)),
                                          DataCell(Text(e.carrier ?? '—')),
                                          DataCell(
                                            Text(_exceptionTier(e) ?? '—'),
                                          ),
                                          DataCell(Text(e.status)),
                                          DataCell(
                                            Text(
                                              _money(
                                                e.financialImpact,
                                                summary.currencyCode,
                                              ),
                                            ),
                                          ),
                                          DataCell(
                                            Text(
                                              e.createdAt == null
                                                  ? '—'
                                                  : DateFormat.yMMMd().format(
                                                      e.createdAt!.toLocal(),
                                                    ),
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Showing ${values.length} of ${summary.criticalExceptions.length} exceptions. Click any row to view ERP, tracking, and invoice records side by side.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textMuted,
                        ),
                      ),
                    ],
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

String? _exceptionTier(CriticalExceptionSummary exception) {
  final erp = exception.recordDetails['erp'];
  if (erp is! Map) return null;
  final tier = erp['customer_tier'];
  return tier is String ? tier : null;
}

Widget _filter(
  String label,
  String? value,
  List<String> options,
  ValueChanged<String?> onChanged,
) => SizedBox(
  width: 210,
  child: DropdownButtonFormField<String?>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label, isDense: true),
    items: [
      DropdownMenuItem<String?>(
        value: null,
        child: Text('All ${label.toLowerCase()}'),
      ),
      for (final option in options)
        DropdownMenuItem<String?>(value: option, child: Text(option)),
    ],
    onChanged: onChanged,
  ),
);

String _money(num? value, String? currency) => value == null
    ? '—'
    : NumberFormat.simpleCurrency(name: currency ?? 'USD').format(value);

class _MessageCard extends StatelessWidget {
  const _MessageCard(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(20), child: Text(message)),
  );
}
