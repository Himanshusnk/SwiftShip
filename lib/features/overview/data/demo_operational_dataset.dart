import '../../reconciliation/domain/reconciliation_dashboard.dart';
import '../domain/dashboard_summary.dart';

/// Deterministic synthetic records for an unauthenticated assignment demo.
/// The same record sizes and exception rules are represented by seed_demo.sql.
abstract final class DemoOperationalDataset {
  static final asOf = DateTime.utc(2026, 12, 31);
  static const orderCount = 60;
  static const trackingEventCount = orderCount * 4;
  static const invoiceCount = orderCount;
  static const quarantineCount = 4;

  static DashboardSummary get summary {
    final carrierExposure = <String, num>{};
    final tierTotals = <String, ({int count, int breached})>{
      'Enterprise': (count: 0, breached: 0),
      'Standard': (count: 0, breached: 0),
    };
    var slaExposure = 0;
    var stalledExposure = 0;
    var billingOvercharges = 0;
    final critical = <CriticalExceptionSummary>[];

    for (var index = 1; index <= orderCount; index++) {
      final tier = index % 3 == 0 ? 'Enterprise' : 'Standard';
      final carrier = switch (index % 3) {
        0 => 'Northstar',
        1 => 'Pacific Freight',
        _ => 'MetroShip',
      };
      final unresolved = index % 4 == 0;
      final penalty = tier == 'Enterprise' ? 50 : 25;
      final orderId = 'SS-ORD-${index.toString().padLeft(3, '0')}';
      final contracted = index % 10 == 0
          ? 62.5
          : index % 6 == 0
          ? 55.0
          : 40.0;
      final recordDetails = _recordDetails(
        index: index,
        orderId: orderId,
        tier: tier,
        carrier: carrier,
        unresolved: unresolved,
        contracted: contracted,
      );
      final current = tierTotals[tier]!;
      tierTotals[tier] = (
        count: current.count + 1,
        breached: current.breached + 1,
      );

      if (unresolved) {
        stalledExposure += penalty;
        carrierExposure.update(
          carrier,
          (value) => value + penalty,
          ifAbsent: () => penalty,
        );
        critical.add(
          CriticalExceptionSummary(
            exceptionId:
                'SS-ORD-${index.toString().padLeft(3, '0')}:Stalled shipment',
            orderId: 'SS-ORD-${index.toString().padLeft(3, '0')}',
            category: 'Stalled shipment',
            carrier: carrier,
            status: 'open',
            financialImpact: penalty,
            createdAt: asOf.subtract(const Duration(hours: 72)),
            recordDetails: recordDetails,
          ),
        );
      } else {
        slaExposure += penalty;
        carrierExposure.update(
          carrier,
          (value) => value + penalty,
          ifAbsent: () => penalty,
        );
        critical.add(
          CriticalExceptionSummary(
            exceptionId:
                'SS-ORD-${index.toString().padLeft(3, '0')}:SLA breach',
            orderId: 'SS-ORD-${index.toString().padLeft(3, '0')}',
            category: 'SLA breach',
            carrier: carrier,
            status: 'open',
            financialImpact: penalty,
            createdAt: asOf.subtract(const Duration(days: 1)),
            recordDetails: recordDetails,
          ),
        );
      }

      if (index % 6 == 0) {
        billingOvercharges += 20;
        carrierExposure.update(
          carrier,
          (value) => value + 20,
          ifAbsent: () => 20,
        );
        critical.add(
          CriticalExceptionSummary(
            exceptionId:
                'SS-INV-${index.toString().padLeft(3, '0')}:Billing overcharge',
            orderId: 'SS-ORD-${index.toString().padLeft(3, '0')}',
            category: 'Billing overcharge',
            carrier: carrier,
            status: 'open',
            financialImpact: 20,
            createdAt: asOf.subtract(const Duration(days: 1)),
            recordDetails: recordDetails,
          ),
        );
      }
    }

    const quarantineReasons = [
      'Unsupported date format',
      'Currency value was not normalized',
      'Tracking event has no matching ERP order',
      'Duplicate invoice identity',
    ];
    for (var index = 1; index <= quarantineCount; index++) {
      critical.add(
        CriticalExceptionSummary(
          exceptionId: 'DEMO-FAULT-$index',
          orderId: 'DEMO-FAULT-$index',
          category: 'Orphan or conflict',
          carrier: null,
          status: 'open',
          financialImpact: 0,
          createdAt: asOf,
          recordDetails: {
            'source_record': {
              'source_system': index == 3
                  ? 'carrier_tracking'
                  : 'erp_or_billing',
              'reason_code': quarantineReasons[index - 1],
            },
          },
        ),
      );
    }

    final byTier = tierTotals.entries
        .map(
          (entry) => DashboardRate(
            label: entry.key,
            rate: 100 * entry.value.breached / entry.value.count,
          ),
        )
        .toList(growable: false);
    critical.sort(
      (a, b) => (b.financialImpact ?? 0).compareTo(a.financialImpact ?? 0),
    );
    return DashboardSummary(
      currencyCode: 'USD',
      totalExposure: slaExposure + stalledExposure + billingOvercharges,
      slaBreachRate: 100,
      billingOvercharges: billingOvercharges,
      quarantinedRecords: quarantineCount,
      exceptionExposure: [
        DashboardAmount(label: 'SLA breach', amount: slaExposure),
        DashboardAmount(label: 'Stalled shipment', amount: stalledExposure),
        DashboardAmount(
          label: 'Billing overcharge',
          amount: billingOvercharges,
        ),
        const DashboardAmount(label: 'Orphan or conflict', amount: 0),
      ],
      carrierExposure: carrierExposure.entries
          .map(
            (entry) => DashboardAmount(label: entry.key, amount: entry.value),
          )
          .toList(growable: false),
      slaByTier: byTier,
      opportunities: const [
        ImprovementOpportunity(
          title: 'Reduce late delivery exposure',
          description: 'Prioritize late delivered enterprise shipments.',
          estimatedValue: 1500,
        ),
        ImprovementOpportunity(
          title: 'Reduce stalled shipment exposure',
          description:
              'Escalate shipments with no update for more than 48 hours.',
          estimatedValue: 500,
        ),
        ImprovementOpportunity(
          title: 'Recover carrier overcharges',
          description: 'Dispute invoices above contracted rates.',
          estimatedValue: 200,
        ),
      ],
      criticalExceptions: critical.toList(growable: false),
      asOf: asOf,
      isDemoData: true,
    );
  }

  static ReconciliationDashboard get reconciliation {
    final records = <ReconciliationRecord>[];
    num totalBilled = 0;
    num totalVariance = 0;
    var varianceCount = 0;

    for (var index = 1; index <= orderCount; index++) {
      final tier = index % 3 == 0 ? 'Enterprise' : 'Standard';
      final carrier = switch (index % 3) {
        0 => 'Northstar',
        1 => 'Pacific Freight',
        _ => 'MetroShip',
      };
      final unresolved = index % 4 == 0;
      final contracted = index % 10 == 0
          ? 62.5
          : index % 6 == 0
          ? 55.0
          : 40.0;
      final variance = index % 6 == 0 ? 20.0 : 0.0;
      final billed = contracted + variance;
      totalBilled += billed;
      totalVariance += variance;
      if (variance > 0) varianceCount++;

      records.add(
        ReconciliationRecord(
          orderId: 'SS-ORD-${index.toString().padLeft(3, '0')}',
          carrier: carrier,
          customerTier: tier,
          status: unresolved ? 'in_transit' : 'delivered',
          latestEventAt: asOf.subtract(Duration(hours: unresolved ? 72 : 24)),
          promisedDeliveryAt: asOf.subtract(const Duration(days: 3)),
          currencyCode: 'USD',
          invoiceCurrencyCode: 'USD',
          invoiceCount: 1,
          contractedAmount: contracted,
          billedAmount: billed,
          billingVariance: variance,
        ),
      );
    }

    return ReconciliationDashboard(
      currencyCode: 'USD',
      orderCount: orderCount,
      trackingLinkedCount: orderCount,
      trackingEventCount: trackingEventCount,
      invoiceCount: invoiceCount,
      unbilledOrderCount: 0,
      billingVarianceCount: varianceCount,
      totalBilledAmount: totalBilled,
      totalBillingVariance: totalVariance,
      records: List.unmodifiable(records),
      asOf: asOf,
      isDemoData: true,
    );
  }
}

Map<String, dynamic> _recordDetails({
  required int index,
  required String orderId,
  required String tier,
  required String carrier,
  required bool unresolved,
  required double contracted,
}) {
  final latestEvent = DemoOperationalDataset.asOf.subtract(
    Duration(hours: unresolved ? 72 : 24),
  );
  final promised = DemoOperationalDataset.asOf.subtract(
    const Duration(days: 3),
  );
  return {
    'erp': {
      'order_id': orderId,
      'customer_tier': tier,
      'promised_delivery_at': promised.toIso8601String(),
      'contracted_shipping_amount': contracted,
    },
    'tracking': {
      'carrier': carrier,
      'latest_status': unresolved ? 'in_transit' : 'delivered',
      'latest_event_at': latestEvent.toIso8601String(),
    },
    'invoice': {
      'invoice_id': 'SS-INV-${index.toString().padLeft(3, '0')}',
      'currency_code': 'USD',
      'billed_amount': contracted + (index % 6 == 0 ? 20 : 0),
    },
  };
}
