import 'package:flutter_test/flutter_test.dart';
import 'package:swiftship_control_center/features/diagnosis/domain/diagnosis_report.dart';
import 'package:swiftship_control_center/features/overview/data/demo_operational_dataset.dart';

void main() {
  test('generates top 3 exceptions and grounded emails from demo data', () {
    final report = DiagnosisReport.fromSummary(DemoOperationalDataset.summary);

    expect(report.topExceptions.length, 3);
    expect(report.topExceptions.first.orderId, 'SS-ORD-006');
    expect(report.topExceptions.first.financialImpact, 70);
    expect(report.emails.length, 2);
    expect(report.emails.first.kind, 'Carrier dispute notice');
    expect(report.emails.last.kind, 'Customer update');
    expect(report.groundingCheck.verified, isTrue);
    expect(report.groundingCheck.issues, isEmpty);
  });

  test('includes exact invoice and contracted amounts in root cause', () {
    final report = DiagnosisReport.fromSummary(DemoOperationalDataset.summary);
    final first = report.topExceptions.first;

    expect(first.rootCause, contains('SS-INV-006'));
    expect(first.rootCause, contains(r'$75.00'));
    expect(first.rootCause, contains(r'$55.00'));
    expect(first.rootCause, contains(r'$20.00'));
  });
}
