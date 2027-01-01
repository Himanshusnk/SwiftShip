import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../features/operations/providers/operations_providers.dart';
import '../../features/overview/domain/dashboard_summary.dart';
import '../../features/overview/providers/overview_providers.dart';
import 'status_badge.dart';

Future<void> showExceptionRecordsDialog(
  BuildContext context,
  CriticalExceptionSummary exception, {
  String? currencyCode,
}) => showDialog<void>(
  context: context,
  builder: (context) => _ExceptionRecordsDialog(
    exception: exception,
    currencyCode: currencyCode ?? 'USD',
  ),
);

class _ExceptionRecordsDialog extends ConsumerStatefulWidget {
  const _ExceptionRecordsDialog({
    required this.exception,
    required this.currencyCode,
  });

  final CriticalExceptionSummary exception;
  final String currencyCode;

  @override
  ConsumerState<_ExceptionRecordsDialog> createState() =>
      _ExceptionRecordsDialogState();
}

class _ExceptionRecordsDialogState
    extends ConsumerState<_ExceptionRecordsDialog> {
  bool _submitting = false;
  late String _status = widget.exception.status;
  String? _feedback;
  bool _isError = false;

  Future<void> _performAction(String action, String label) async {
    setState(() {
      _submitting = true;
      _feedback = null;
      _isError = false;
    });

    try {
      final newStatus = await ref
          .read(operationsRepositoryProvider)
          .recordExceptionAction(
            exceptionKey: widget.exception.exceptionId,
            orderId: widget.exception.orderId ?? widget.exception.exceptionId,
            category: widget.exception.category,
            action: action,
          );
      ref.invalidate(overviewDashboardProvider);
      ref.invalidate(auditLogsProvider);
      if (!mounted) return;
      setState(() {
        _status = newStatus;
        _submitting = false;
        _feedback = '$label saved to Supabase audit log (status: $newStatus).';
      });
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _isError = true;
        _feedback = error.message;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _isError = true;
        _feedback = 'Could not record action.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final exception = widget.exception;
    final records = exception.recordDetails;
    final palette = AppPalette.of(context);
    final tone = _status == 'resolved'
        ? StatusTone.healthy
        : _status == 'in_review'
        ? StatusTone.neutral
        : StatusTone.warning;

    return AlertDialog(
      title: Row(
        children: [
          Expanded(
            child: Text(
              '${exception.category}: ${exception.orderId ?? exception.exceptionId}',
            ),
          ),
          const SizedBox(width: 8),
          StatusBadge(
            label: _status.replaceAll('_', ' ').toUpperCase(),
            tone: tone,
          ),
        ],
      ),
      content: SizedBox(
        width: 680,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Calculated exposure: ${_formatMoney(exception.financialImpact, widget.currencyCode)}',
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
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 10),
              Text(
                'Operator actions (saved to PostgreSQL audit_logs)',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: palette.textMuted,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _submitting
                        ? null
                        : () => _performAction(
                            'approve_dispute',
                            'Dispute approved',
                          ),
                    icon: const Icon(Icons.gavel_outlined, size: 17),
                    label: const Text('Approve Dispute'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _submitting
                        ? null
                        : () => _performAction(
                            'mark_resolved',
                            'Marked resolved',
                          ),
                    icon: const Icon(Icons.check_circle_outline, size: 17),
                    label: const Text('Mark Resolved'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _submitting
                        ? null
                        : () => _performAction('escalate', 'Escalated'),
                    icon: const Icon(Icons.priority_high_outlined, size: 17),
                    label: const Text('Escalate'),
                  ),
                ],
              ),
              if (_submitting) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ],
              if (_feedback != null) ...[
                const SizedBox(height: 10),
                Text(
                  _feedback!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _isError ? palette.critical : palette.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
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
  }
}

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
