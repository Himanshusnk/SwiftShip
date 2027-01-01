import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../../operations/domain/operations_models.dart';
import '../../../operations/providers/operations_providers.dart';
import '../../../overview/providers/overview_providers.dart';
import '../../../reconciliation/providers/reconciliation_providers.dart';

class QuarantineScreen extends ConsumerWidget {
  const QuarantineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recordsAsync = ref.watch(quarantineRecordsProvider);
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
                          'Inspect, edit, and replay held malformed, duplicate, or orphan source records directly into PostgreSQL.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: palette.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      ref.invalidate(quarantineRecordsProvider);
                      ref.invalidate(overviewDashboardProvider);
                    },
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
                  'Tip: fix invalid dates (e.g. "2026-12-31T00:00:00Z"), ISO currencies (e.g. "USD"), amounts, or point orphan events to an existing order (e.g. "SS-ORD-001"), then click Replay. Renamed ERP column "order_ref" is also accepted.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.text),
                ),
              ),
              const SizedBox(height: 16),
              recordsAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (error, stack) => const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Quarantine data is unavailable. Check the Supabase connection and list_quarantine_records RPC.',
                    ),
                  ),
                ),
                data: (rows) {
                  if (rows.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('No quarantined records found.'),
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
                          DataColumn(label: Text('Action')),
                        ],
                        rows: [
                          for (final item in rows)
                            DataRow(
                              cells: [
                                DataCell(Text(item.sourceRecordKey)),
                                DataCell(Text(item.sourceSystem)),
                                DataCell(Text(item.reasonCode)),
                                DataCell(
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 340,
                                    ),
                                    child: Text(
                                      item.reasonDetail,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  StatusBadge(
                                    label: item.resolutionStatus.toUpperCase(),
                                    tone: item.isOpen
                                        ? StatusTone.warning
                                        : StatusTone.healthy,
                                  ),
                                ),
                                DataCell(
                                  item.isOpen
                                      ? FilledButton.tonalIcon(
                                          onPressed: () =>
                                              _openReplayDialog(context, item),
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 16,
                                          ),
                                          label: const Text('Edit & Replay'),
                                        )
                                      : const Text('Normalized'),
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

  Future<void> _openReplayDialog(
    BuildContext context,
    QuarantineRecord record,
  ) => showDialog<void>(
    context: context,
    builder: (context) => _ReplayDialog(record: record),
  );
}

class _ReplayDialog extends ConsumerStatefulWidget {
  const _ReplayDialog({required this.record});

  final QuarantineRecord record;

  @override
  ConsumerState<_ReplayDialog> createState() => _ReplayDialogState();
}

class _ReplayDialogState extends ConsumerState<_ReplayDialog> {
  late final _controller = TextEditingController(
    text: widget.record.prettyPayload,
  );
  bool _submitting = false;
  String? _message;
  bool _isError = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _replay() async {
    Map<String, dynamic> parsed;
    try {
      final decoded = jsonDecode(_controller.text);
      if (decoded is! Map) {
        throw const FormatException('Payload must be a JSON object.');
      }
      parsed = Map<String, dynamic>.from(decoded);
    } on Object catch (error) {
      setState(() {
        _isError = true;
        _message = 'Invalid JSON: $error';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _message = null;
      _isError = false;
    });

    try {
      final result = await ref
          .read(operationsRepositoryProvider)
          .replayQuarantineRecord(
            quarantineId: widget.record.id,
            payload: parsed,
          );
      ref.invalidate(quarantineRecordsProvider);
      ref.invalidate(overviewDashboardProvider);
      ref.invalidate(reconciliationDashboardProvider);
      ref.invalidate(auditLogsProvider);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _isError = !result.ok;
        _message = result.message;
      });
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _isError = true;
        _message = error.message;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _isError = true;
        _message = 'Replay request failed.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return AlertDialog(
      title: Text('Edit & Replay: ${widget.record.sourceRecordKey}'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Source: ${widget.record.sourceSystem} · Reason: ${widget.record.reasonCode}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: palette.textMuted),
              ),
              const SizedBox(height: 4),
              Text(
                widget.record.reasonDetail,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _controller,
                maxLines: 10,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Source JSON payload',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              if (_submitting) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ],
              if (_message != null) ...[
                const SizedBox(height: 10),
                Text(
                  _message!,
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
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          onPressed: _submitting ? null : _replay,
          icon: const Icon(Icons.replay, size: 17),
          label: const Text('Replay into Pipeline'),
        ),
      ],
    );
  }
}
