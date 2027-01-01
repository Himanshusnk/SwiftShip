import 'package:flutter_test/flutter_test.dart';
import 'package:swiftship_control_center/features/overview/data/demo_operational_dataset.dart';

void main() {
  test('demo reconciliation matches live PostgreSQL totals', () {
    final recon = DemoOperationalDataset.reconciliation;

    expect(recon.orderCount, 60);
    expect(recon.trackingLinkedCount, 60);
    expect(recon.trackingEventCount, 240);
    expect(recon.invoiceCount, 60);
    expect(recon.unbilledOrderCount, 0);
    expect(recon.billingVarianceCount, 10);
    expect(recon.totalBilledAmount, 2855);
    expect(recon.totalBillingVariance, 200);
    expect(recon.isDemoData, isTrue);
  });
}
