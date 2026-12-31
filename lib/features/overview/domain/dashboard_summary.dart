import '../../../core/errors/app_exception.dart';

class DashboardSummary {
  const DashboardSummary({
    required this.currencyCode,
    required this.totalExposure,
    required this.slaBreachRate,
    required this.billingOvercharges,
    required this.quarantinedRecords,
    required this.exceptionExposure,
    required this.carrierExposure,
    required this.slaByTier,
    required this.opportunities,
    required this.criticalExceptions,
    required this.asOf,
    this.isDemoData = false,
  });

  final String? currencyCode;
  final num? totalExposure;
  final num? slaBreachRate;
  final num? billingOvercharges;
  final int? quarantinedRecords;
  final List<DashboardAmount> exceptionExposure;
  final List<DashboardAmount> carrierExposure;
  final List<DashboardRate> slaByTier;
  final List<ImprovementOpportunity> opportunities;
  final List<CriticalExceptionSummary> criticalExceptions;
  final DateTime? asOf;
  final bool isDemoData;

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    return DashboardSummary(
      currencyCode: _string(json['currency_code']),
      totalExposure: _number(json['total_financial_exposure']),
      slaBreachRate: _number(json['sla_breach_rate']),
      billingOvercharges: _number(json['billing_overcharges']),
      quarantinedRecords: _integer(json['quarantined_records']),
      exceptionExposure: _list(
        json['exposure_by_exception_type'],
      ).map(DashboardAmount.fromJson).toList(growable: false),
      carrierExposure: _list(
        json['carrier_exposure'],
      ).map(DashboardAmount.fromJson).toList(growable: false),
      slaByTier: _list(
        json['sla_by_customer_tier'],
      ).map(DashboardRate.fromJson).toList(growable: false),
      opportunities: _list(
        json['improvement_opportunities'],
      ).map(ImprovementOpportunity.fromJson).toList(growable: false),
      criticalExceptions: _list(
        json['critical_exceptions'],
      ).map(CriticalExceptionSummary.fromJson).toList(growable: false),
      asOf: DateTime.tryParse(_string(json['as_of']) ?? ''),
      isDemoData: false,
    );
  }
}

class DashboardAmount {
  const DashboardAmount({required this.label, required this.amount});

  final String label;
  final num amount;

  factory DashboardAmount.fromJson(Map<String, dynamic> json) {
    final amount = _number(json['amount']);
    if (amount == null) {
      throw const DataAccessException(
        'Dashboard response is missing an amount value.',
      );
    }
    return DashboardAmount(
      label: _string(json['label']) ?? 'Uncategorized',
      amount: amount,
    );
  }
}

class DashboardRate {
  const DashboardRate({required this.label, required this.rate});

  final String label;
  final num rate;

  factory DashboardRate.fromJson(Map<String, dynamic> json) {
    final rate = _number(json['sla_breach_rate']);
    if (rate == null) {
      throw const DataAccessException(
        'Dashboard response is missing an SLA rate value.',
      );
    }
    return DashboardRate(
      label: _string(json['label']) ?? 'Unspecified',
      rate: rate,
    );
  }
}

class ImprovementOpportunity {
  const ImprovementOpportunity({
    required this.title,
    required this.description,
    required this.estimatedValue,
  });

  final String title;
  final String description;
  final num? estimatedValue;

  factory ImprovementOpportunity.fromJson(Map<String, dynamic> json) =>
      ImprovementOpportunity(
        title: _string(json['title']) ?? 'Improvement opportunity',
        description: _string(json['description']) ?? '',
        estimatedValue: _number(json['estimated_value']),
      );
}

class CriticalExceptionSummary {
  const CriticalExceptionSummary({
    required this.exceptionId,
    required this.orderId,
    required this.category,
    required this.carrier,
    required this.status,
    required this.financialImpact,
    required this.createdAt,
    this.recordDetails = const {},
  });

  final String exceptionId;
  final String? orderId;
  final String category;
  final String? carrier;
  final String status;
  final num? financialImpact;
  final DateTime? createdAt;
  final Map<String, dynamic> recordDetails;

  factory CriticalExceptionSummary.fromJson(Map<String, dynamic> json) =>
      CriticalExceptionSummary(
        exceptionId: _string(json['exception_id']) ?? '',
        orderId: _string(json['order_id']),
        category: _string(json['category']) ?? 'Exception',
        carrier: _string(json['carrier']),
        status: _string(json['status']) ?? 'open',
        financialImpact: _number(json['financial_impact']),
        createdAt: DateTime.tryParse(_string(json['created_at']) ?? ''),
        recordDetails: _object(json['record_details']),
      );
}

List<Map<String, dynamic>> _list(Object? value) {
  if (value == null) return const [];
  if (value is! List) {
    throw const DataAccessException('Dashboard response has an invalid list.');
  }
  return value
      .map((item) {
        if (item is! Map) {
          throw const DataAccessException(
            'Dashboard response has an invalid row.',
          );
        }
        return Map<String, dynamic>.from(item);
      })
      .toList(growable: false);
}

String? _string(Object? value) => value is String ? value : null;

num? _number(Object? value) => value is num ? value : num.tryParse('$value');

int? _integer(Object? value) => value is int ? value : int.tryParse('$value');

Map<String, dynamic> _object(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};
