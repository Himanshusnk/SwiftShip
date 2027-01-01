import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../features/overview/domain/dashboard_summary.dart';

Future<void> showExceptionRecordsDialog(
  BuildContext context,
  CriticalExceptionSummary exception, {
  String? currencyCode,
}) => showDialog<void>(
  context: context,
  builder: (context) {
    final records = exception.recordDetails;
    final resolvedCurrency = currencyCode ?? 'USD';
    return AlertDialog(
      title: Text(
        '${exception.category}: ${exception.orderId ?? exception.exceptionId}',
      ),
      content: SizedBox(
        width: 680,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Calculated exposure: ${_formatMoney(exception.financialImpact, resolvedCurrency)}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: 215,
                    child: _SourceRecordCard(
                      title: 'ERP order',
                      values: records['erp'],
                    ),
                  ),
                  SizedBox(
                    width: 215,
                    child: _SourceRecordCard(
                      title: 'Carrier tracking',
                      values: records['tracking'],
                    ),
                  ),
                  SizedBox(
                    width: 215,
                    child: _SourceRecordCard(
                      title: 'Invoice',
                      values: records['invoice'],
                    ),
                  ),
                  SizedBox(
                    width: 440,
                    child: _SourceRecordCard(
                      title: 'Quarantined source row',
                      values: records['source_record'],
                    ),
                  ),
                ],
              ),
              if (records.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Source record details are unavailable for this row.',
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  },
);

class _SourceRecordCard extends StatelessWidget {
  const _SourceRecordCard({required this.title, required this.values});

  final String title;
  final Object? values;

  @override
  Widget build(BuildContext context) {
    final record = values;
    if (record is! Map || record.isEmpty) return const SizedBox.shrink();
    final entries = Map<String, dynamic>.from(record).entries;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            for (final entry in entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: SelectableText(
                  '${entry.key.replaceAll('_', ' ')}: ${entry.value}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _formatMoney(num? value, String currencyCode) => value == null
    ? '—'
    : NumberFormat.simpleCurrency(name: currencyCode).format(value);
