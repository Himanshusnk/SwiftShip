import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/reconciliation_dashboard.dart';
import '../../providers/reconciliation_providers.dart';

class ReconciliationScreen extends ConsumerStatefulWidget {
  const ReconciliationScreen({super.key});
  @override
  ConsumerState<ReconciliationScreen> createState() =>
      _ReconciliationScreenState();
}

class _ReconciliationScreenState extends ConsumerState<ReconciliationScreen> {
  String? _carrier;
  String? _tier;
  String? _status;

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(reconciliationDashboardProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reconciliation',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Compare ERP orders, carrier events and billed records.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: AppPalette.of(context).textMuted,
                              ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        ref.invalidate(reconciliationDashboardProvider),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              dashboard.when(
                loading: () => const LinearProgressIndicator(),
                error: (error, stack) => const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Reconciliation data is unavailable. Check the Supabase connection and reporting permissions.',
                    ),
                  ),
                ),
                data: (data) => _Dashboard(
                  data: data,
                  carrier: _carrier,
                  tier: _tier,
                  status: _status,
                  onCarrier: (v) => setState(() => _carrier = v),
                  onTier: (v) => setState(() => _tier = v),
                  onStatus: (v) => setState(() => _status = v),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({
    required this.data,
    required this.carrier,
    required this.tier,
    required this.status,
    required this.onCarrier,
    required this.onTier,
    required this.onStatus,
  });
  final ReconciliationDashboard data;
  final String? carrier;
  final String? tier;
  final String? status;
  final ValueChanged<String?> onCarrier;
  final ValueChanged<String?> onTier;
  final ValueChanged<String?> onStatus;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final records = data.records
        .where(
          (r) =>
              (carrier == null || r.carrier == carrier) &&
              (tier == null || r.customerTier == tier) &&
              (status == null || r.status == status),
        )
        .toList();
    final money = NumberFormat.simpleCurrency(name: data.currencyCode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.isDemoData) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.warningSurface,
              border: Border.all(color: palette.warningBorder),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Showing synthetic demo reconciliation dataset because Supabase environment variables are not configured in this build.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.text),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _metric(context, 'ERP orders', '${data.orderCount}'),
            _metric(
              context,
              'Tracking linked',
              '${data.trackingLinkedCount} / ${data.orderCount}',
            ),
            _metric(context, 'Tracking events', '${data.trackingEventCount}'),
            _metric(context, 'Invoices', '${data.invoiceCount}'),
            _metric(context, 'Unbilled orders', '${data.unbilledOrderCount}'),
            _metric(
              context,
              'Total billed',
              money.format(data.totalBilledAmount),
            ),
            _metric(
              context,
              'Billing variance',
              money.format(data.totalBillingVariance),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            _filter(
              'Carrier',
              carrier,
              data.records
                  .map((r) => r.carrier)
                  .whereType<String>()
                  .toSet()
                  .toList()
                ..sort(),
              onCarrier,
            ),
            _filter(
              'Customer tier',
              tier,
              data.records.map((r) => r.customerTier).toSet().toList()..sort(),
              onTier,
            ),
            _filter(
              'Tracking status',
              status,
              data.records.map((r) => r.status).toSet().toList()..sort(),
              onStatus,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: records.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No orders match these filters.'),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Order')),
                      DataColumn(label: Text('Carrier')),
                      DataColumn(label: Text('Tier')),
                      DataColumn(label: Text('Tracking status')),
                      DataColumn(label: Text('Invoices')),
                      DataColumn(label: Text('Contracted')),
                      DataColumn(label: Text('Billed')),
                      DataColumn(label: Text('Variance')),
                    ],
                    rows: [
                      for (final row in records)
                        DataRow(
                          cells: [
                            DataCell(Text(row.orderId)),
                            DataCell(Text(row.carrier ?? '—')),
                            DataCell(Text(row.customerTier)),
                            DataCell(Text(row.status)),
                            DataCell(Text('${row.invoiceCount}')),
                            DataCell(Text(money.format(row.contractedAmount))),
                            DataCell(Text(money.format(row.billedAmount))),
                            DataCell(Text(money.format(row.billingVariance))),
                          ],
                        ),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 8),
        Text(
          'Financial amounts and variances are calculated in PostgreSQL. Showing ${records.length} of ${data.records.length} orders.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppPalette.of(context).textMuted,
          ),
        ),
      ],
    );
  }
}

Widget _metric(BuildContext context, String label, String value) => SizedBox(
  width: 190,
  child: Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppPalette.of(context).textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    ),
  ),
);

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
