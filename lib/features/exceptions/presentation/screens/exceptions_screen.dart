import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../features/overview/providers/overview_providers.dart';

class ExceptionsScreen extends ConsumerStatefulWidget {
  const ExceptionsScreen({super.key});

  @override
  ConsumerState<ExceptionsScreen> createState() => _ExceptionsScreenState();
}

class _ExceptionsScreenState extends ConsumerState<ExceptionsScreen> {
  String? _category;
  String? _carrier;
  String? _status;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(overviewDashboardProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Exceptions',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 5),
              Text(
                'Investigate shipment, invoice and service-level discrepancies.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppPalette.of(context).textMuted,
                ),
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
                            (_status == null || value.status == _status),
                      )
                      .toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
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
                            'Status',
                            _status,
                            summary.criticalExceptions
                                .map((e) => e.status)
                                .toSet()
                                .toList()
                              ..sort(),
                            (v) => setState(() => _status = v),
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
                                    DataColumn(label: Text('Status')),
                                    DataColumn(label: Text('Financial impact')),
                                    DataColumn(label: Text('Detected')),
                                  ],
                                  rows: [
                                    for (final e in values)
                                      DataRow(
                                        cells: [
                                          DataCell(
                                            Text(e.orderId ?? e.exceptionId),
                                          ),
                                          DataCell(Text(e.category)),
                                          DataCell(Text(e.carrier ?? '—')),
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

Widget _filter(
  String label,
  String? value,
  List<String> options,
  ValueChanged<String?> onChanged,
) => SizedBox(
  width: 220,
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
