import 'dart:convert';

import 'package:csv/csv.dart';

class SourceFilePreview {
  const SourceFilePreview({
    required this.columns,
    required this.rows,
    required this.recordCount,
  });

  final List<String> columns;
  final List<List<String>> rows;
  final int recordCount;

  static SourceFilePreview parse(String extension, String content) =>
      switch (extension.toLowerCase()) {
        'csv' => fromCsv(content),
        'json' => fromJson(content),
        _ => throw const FormatException('Choose a .csv or .json file.'),
      };

  static SourceFilePreview fromCsv(String content) {
    final sourceRows = Csv().decode(content);
    if (sourceRows.isEmpty) {
      throw const FormatException('The CSV file is empty.');
    }

    final headers = sourceRows.first.map((value) => '$value'.trim()).toList();
    if (headers.isEmpty || headers.every((value) => value.isEmpty)) {
      throw const FormatException('The CSV header row is empty.');
    }
    if (headers.toSet().length != headers.length) {
      throw const FormatException('The CSV contains duplicate column names.');
    }

    final records = sourceRows
        .skip(1)
        .where((row) => row.any((value) => '$value'.trim().isNotEmpty))
        .toList(growable: false);
    final malformed = records.indexWhere((row) => row.length != headers.length);
    if (malformed >= 0) {
      throw FormatException(
        'Row ${malformed + 2} has ${records[malformed].length} cells; expected ${headers.length}.',
      );
    }

    return SourceFilePreview(
      columns: List.unmodifiable(headers),
      rows: List.unmodifiable(
        records
            .take(5)
            .map(
              (row) => List<String>.unmodifiable(row.map((value) => '$value')),
            ),
      ),
      recordCount: records.length,
    );
  }

  static SourceFilePreview fromJson(String content) {
    final decoded = jsonDecode(content);
    if (decoded is! List || decoded.any((row) => row is! Map)) {
      throw const FormatException(
        'JSON must contain an array of record objects.',
      );
    }
    final records = decoded.cast<Map>();
    if (records.isEmpty) {
      throw const FormatException('The JSON array is empty.');
    }

    final headers = records.first.keys.map((key) => '$key').toList();
    if (headers.isEmpty) {
      throw const FormatException('JSON record objects have no fields.');
    }
    final headerSet = headers.toSet();
    final inconsistent = records.indexWhere((record) {
      final recordKeys = record.keys.map((key) => '$key').toSet();
      return recordKeys.difference(headerSet).isNotEmpty ||
          headerSet.difference(recordKeys).isNotEmpty;
    });
    if (inconsistent >= 0) {
      throw FormatException(
        'JSON record ${inconsistent + 1} has different fields from the first record.',
      );
    }

    return SourceFilePreview(
      columns: List.unmodifiable(headers),
      rows: List.unmodifiable(
        records
            .take(5)
            .map(
              (record) => List<String>.unmodifiable(
                headers.map((key) => '${record[key] ?? ''}'),
              ),
            ),
      ),
      recordCount: records.length,
    );
  }
}
