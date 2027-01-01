import '../../../core/errors/app_exception.dart';

class ReconciliationDashboard {
  const ReconciliationDashboard({
    required this.currencyCode,
    required this.orderCount,
    required this.trackingLinkedCount,
    required this.trackingEventCount,
    required this.invoiceCount,
    required this.unbilledOrderCount,
    required this.billingVarianceCount,
    required this.totalBilledAmount,
    required this.totalBillingVariance,
    required this.records,
    required this.asOf,
    this.isDemoData = false,
  });

  final String currencyCode;
  final int orderCount;
  final int trackingLinkedCount;
  final int trackingEventCount;
  final int invoiceCount;
  final int unbilledOrderCount;
  final int billingVarianceCount;
  final num totalBilledAmount;
  final num totalBillingVariance;
  final List<ReconciliationRecord> records;
  final DateTime? asOf;
  final bool isDemoData;

  factory ReconciliationDashboard.fromJson(Map<String, dynamic> json) {
    final rawRecords = json['records'];
    if (rawRecords is! List) {
      throw const DataAccessException(
        'Reconciliation response has no records.',
      );
    }
    return ReconciliationDashboard(
      currencyCode: _string(json['currency_code']) ?? 'USD',
      orderCount: _int(json['order_count']),
      trackingLinkedCount: _int(json['tracking_linked_count']),
      trackingEventCount: _int(json['tracking_event_count']),
      invoiceCount: _int(json['invoice_count']),
      unbilledOrderCount: _int(json['unbilled_order_count']),
      billingVarianceCount: _int(json['billing_variance_count']),
      totalBilledAmount: _num(json['total_billed_amount']),
      totalBillingVariance: _num(json['total_billing_variance']),
      records: rawRecords
          .map((row) {
            if (row is! Map) {
              throw const DataAccessException('Reconciliation row is invalid.');
            }
            return ReconciliationRecord.fromJson(
              Map<String, dynamic>.from(row),
            );
          })
          .toList(growable: false),
      asOf: DateTime.tryParse(_string(json['as_of']) ?? ''),
    );
  }
}

class ReconciliationRecord {
  const ReconciliationRecord({
    required this.orderId,
    required this.carrier,
    required this.customerTier,
    required this.status,
    required this.latestEventAt,
    required this.promisedDeliveryAt,
    required this.currencyCode,
    required this.invoiceCurrencyCode,
    required this.invoiceCount,
    required this.contractedAmount,
    required this.billedAmount,
    required this.billingVariance,
  });

  final String orderId;
  final String? carrier;
  final String customerTier;
  final String status;
  final DateTime? latestEventAt;
  final DateTime? promisedDeliveryAt;
  final String currencyCode;
  final String invoiceCurrencyCode;
  final int invoiceCount;
  final num contractedAmount;
  final num billedAmount;
  final num billingVariance;

  factory ReconciliationRecord.fromJson(Map<String, dynamic> json) =>
      ReconciliationRecord(
        orderId: _string(json['order_id']) ?? '',
        carrier: _string(json['carrier']),
        customerTier: _string(json['customer_tier']) ?? 'Unspecified',
        status: _string(json['status']) ?? 'not_received',
        latestEventAt: DateTime.tryParse(
          _string(json['latest_event_at']) ?? '',
        ),
        promisedDeliveryAt: DateTime.tryParse(
          _string(json['promised_delivery_at']) ?? '',
        ),
        currencyCode: _string(json['currency_code']) ?? 'USD',
        invoiceCurrencyCode: _string(json['invoice_currency_code']) ?? 'USD',
        invoiceCount: _int(json['invoice_count']),
        contractedAmount: _num(json['contracted_shipping_amount']),
        billedAmount: _num(json['billed_amount']),
        billingVariance: _num(json['billing_variance']),
      );
}

String? _string(Object? value) => value is String ? value : null;
int _int(Object? value) => value is int ? value : int.tryParse('$value') ?? 0;
num _num(Object? value) => value is num ? value : num.tryParse('$value') ?? 0;
