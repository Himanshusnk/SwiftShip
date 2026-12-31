import 'package:flutter_test/flutter_test.dart';
import 'package:swiftship_control_center/features/overview/data/demo_operational_dataset.dart';
import 'package:swiftship_control_center/features/overview/domain/dashboard_summary.dart';

void main() {
  test('demo records and calculated risk match the seed specification', () {
    final summary = DemoOperationalDataset.summary;

    expect(DemoOperationalDataset.orderCount, 60);
    expect(DemoOperationalDataset.trackingEventCount, 240);
    expect(DemoOperationalDataset.invoiceCount, 60);
    expect(summary.quarantinedRecords, 4);
    expect(summary.slaBreachRate, 100);
    expect(summary.billingOvercharges, 200);
    expect(summary.totalExposure, 2200);
    expect(summary.isDemoData, isTrue);
  });

  group('DashboardSummary.fromJson', () {
    test('maps database metrics and breakdowns without recalculating them', () {
      final summary = DashboardSummary.fromJson({
        'currency_code': 'USD',
        'total_financial_exposure': 420.5,
        'sla_breach_rate': 7.25,
        'billing_overcharges': 95,
        'quarantined_records': 3,
        'exposure_by_exception_type': [
          {'label': 'Late delivery', 'amount': 120.5},
        ],
        'carrier_exposure': [
          {'label': 'Carrier One', 'amount': 120.5},
        ],
        'sla_by_customer_tier': [
          {'label': 'Enterprise', 'sla_breach_rate': 2.5},
        ],
        'improvement_opportunities': [
          {
            'title': 'Review carrier route',
            'description': 'Returned by database',
            'estimated_value': 40,
          },
        ],
        'critical_exceptions': [
          {
            'exception_id': 'ex-1',
            'order_id': 'ord-1',
            'category': 'Late delivery',
            'carrier': 'Carrier One',
            'status': 'open',
            'financial_impact': 120.5,
            'created_at': '2026-12-30T10:00:00Z',
          },
        ],
        'as_of': '2026-12-30T10:00:00Z',
      });

      expect(summary.totalExposure, 420.5);
      expect(summary.slaBreachRate, 7.25);
      expect(summary.exceptionExposure.single.amount, 120.5);
      expect(summary.opportunities.single.estimatedValue, 40);
      expect(summary.criticalExceptions.single.exceptionId, 'ex-1');
      expect(summary.asOf, DateTime.utc(2026, 12, 30, 10));
    });

    test('keeps absent currency and metrics unavailable', () {
      final summary = DashboardSummary.fromJson(const {});

      expect(summary.currencyCode, isNull);
      expect(summary.totalExposure, isNull);
      expect(summary.slaBreachRate, isNull);
      expect(summary.exceptionExposure, isEmpty);
    });

    test('rejects malformed financial breakdowns instead of showing zero', () {
      expect(
        () => DashboardSummary.fromJson({
          'exposure_by_exception_type': [
            {'label': 'Late delivery'},
          ],
        }),
        throwsA(isA<Exception>()),
      );
    });
  });
}
