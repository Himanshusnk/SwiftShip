import 'package:flutter_test/flutter_test.dart';
import 'package:swiftship_control_center/features/ingestion/domain/source_file_preview.dart';

void main() {
  group('SourceFilePreview', () {
    test('parses CSV headers and previews the first records', () {
      final preview = SourceFilePreview.parse(
        'csv',
        'order_id,tracking_number\nORD-1,TRK-1\nORD-2,TRK-2',
      );

      expect(preview.columns, ['order_id', 'tracking_number']);
      expect(preview.recordCount, 2);
      expect(preview.rows, [
        ['ORD-1', 'TRK-1'],
        ['ORD-2', 'TRK-2'],
      ]);
    });

    test('rejects rows with a different CSV field count', () {
      expect(
        () => SourceFilePreview.fromCsv('order_id,amount\nORD-1'),
        throwsA(isA<FormatException>()),
      );
    });

    test('parses JSON objects and rejects inconsistent object fields', () {
      final preview = SourceFilePreview.fromJson(
        '[{"order_id":"ORD-1","tracking":"TRK-1"}]',
      );
      expect(preview.columns, ['order_id', 'tracking']);
      expect(preview.recordCount, 1);

      expect(
        () => SourceFilePreview.fromJson(
          '[{"order_id":"ORD-1"},{"order_id":"ORD-2","extra":true}]',
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
