import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../domain/source_file_preview.dart';

class IngestionScreen extends StatefulWidget {
  const IngestionScreen({super.key});

  @override
  State<IngestionScreen> createState() => _IngestionScreenState();
}

class _IngestionScreenState extends State<IngestionScreen> {
  static const _maximumFileBytes = 10 * 1024 * 1024;

  String _sourceSystem = 'ERP order management';
  String? _fileName;
  List<String> _columns = const [];
  List<List<String>> _previewRows = const [];
  int _recordCount = 0;
  String? _fileError;
  bool _isReading = false;

  Future<void> _selectFile() async {
    setState(() {
      _isReading = true;
      _fileError = null;
    });

    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Select a CSV or JSON source file',
        type: FileType.custom,
        allowedExtensions: const ['csv', 'json'],
      );
      if (!mounted) return;
      if (file == null) {
        setState(() => _isReading = false);
        return;
      }

      final fileLength = file.lengthSync();
      if (fileLength != null && fileLength > _maximumFileBytes) {
        throw const FormatException('Choose a file smaller than 10 MB.');
      }

      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > _maximumFileBytes) {
        throw const FormatException('Choose a file smaller than 10 MB.');
      }

      final content = utf8.decode(bytes, allowMalformed: false);
      final extension = file.extension?.toLowerCase();
      final parsed = SourceFilePreview.parse(extension ?? '', content);

      setState(() {
        _fileName = file.name;
        _columns = parsed.columns;
        _previewRows = parsed.rows;
        _recordCount = parsed.recordCount;
        _fileError = null;
        _isReading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _fileError = error is FormatException
            ? error.message
            : 'The selected file could not be read. Check its encoding and structure.';
        _fileName = null;
        _columns = const [];
        _previewRows = const [];
        _recordCount = 0;
        _isReading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Prepare a source file',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 5),
            Text(
              'Inspect the file locally before it reaches an ingestion service.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppPalette.of(context).textMuted,
              ),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Source system',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: 360,
                      child: DropdownButtonFormField<String>(
                        initialValue: _sourceSystem,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          labelText: 'Choose a source',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'ERP order management',
                            child: Text('ERP order management'),
                          ),
                          DropdownMenuItem(
                            value: 'Carrier tracking',
                            child: Text('Carrier tracking'),
                          ),
                          DropdownMenuItem(
                            value: 'Carrier billing',
                            child: Text('Carrier billing'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _sourceSystem = value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    _FilePickerPanel(
                      fileName: _fileName,
                      isReading: _isReading,
                      error: _fileError,
                      onSelect: _isReading ? null : _selectFile,
                    ),
                  ],
                ),
              ),
            ),
            if (_fileName != null) ...[
              const SizedBox(height: 14),
              _FileReviewCard(
                fileName: _fileName!,
                sourceSystem: _sourceSystem,
                columns: _columns,
                previewRows: _previewRows,
                recordCount: _recordCount,
              ),
            ],
            const SizedBox(height: 14),
            const _IngestionBoundaryNotice(),
          ],
        ),
      ),
    ),
  );
}

class _FilePickerPanel extends StatelessWidget {
  const _FilePickerPanel({
    required this.fileName,
    required this.isReading,
    required this.error,
    required this.onSelect,
  });

  final String? fileName;
  final bool isReading;
  final String? error;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: AppPalette.of(context).canvas,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: AppPalette.of(context).border),
    ),
    child: Column(
      children: [
        Icon(
          fileName == null
              ? Icons.cloud_upload_outlined
              : Icons.description_outlined,
          size: 28,
          color: AppPalette.of(context).primary,
        ),
        const SizedBox(height: 9),
        Text(
          fileName ?? 'Choose a CSV or JSON file',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'UTF-8 · Up to 10 MB · File contents stay in the browser',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onSelect,
          icon: isReading
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.folder_open_outlined, size: 18),
          label: Text(isReading ? 'Reading file…' : 'Select file'),
        ),
        if (error != null) ...[
          const SizedBox(height: 10),
          Text(
            error!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppPalette.of(context).critical,
            ),
          ),
        ],
      ],
    ),
  );
}

class _FileReviewCard extends StatelessWidget {
  const _FileReviewCard({
    required this.fileName,
    required this.sourceSystem,
    required this.columns,
    required this.previewRows,
    required this.recordCount,
  });

  final String fileName;
  final String sourceSystem;
  final List<String> columns;
  final List<List<String>> previewRows;
  final int recordCount;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'File review',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const StatusBadge(
                label: 'LOCAL PREVIEW',
                tone: StatusTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$fileName · $sourceSystem · $recordCount records',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          Text(
            'Detected columns',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final column in columns)
                Chip(
                  label: Text(column),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: AppPalette.of(context).canvas,
                  side: BorderSide(color: AppPalette.of(context).border),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (previewRows.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 40,
                dataRowMinHeight: 38,
                dataRowMaxHeight: 54,
                columns: [
                  for (final column in columns) DataColumn(label: Text(column)),
                ],
                rows: [
                  for (final row in previewRows)
                    DataRow(
                      cells: [
                        for (final value in row)
                          DataCell(
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 220),
                              child: Text(
                                value,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _IngestionBoundaryNotice extends StatelessWidget {
  const _IngestionBoundaryNotice();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.lock_outline,
            color: AppPalette.of(context).warning,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Upload is disabled until a secured ingestion endpoint is deployed. The browser key must not be allowed to write raw operational data, and the file has not been sent anywhere.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppPalette.of(context).text,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
