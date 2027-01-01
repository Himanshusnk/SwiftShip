import 'package:intl/intl.dart';

import '../../overview/domain/dashboard_summary.dart';

class DiagnosisItem {
  const DiagnosisItem({
    required this.orderId,
    required this.category,
    required this.carrier,
    required this.customerTier,
    required this.promisedAt,
    required this.latestEventAt,
    required this.latestStatus,
    required this.invoiceId,
    required this.contractedAmount,
    required this.billedAmount,
    required this.financialImpact,
    required this.rootCause,
    required this.recommendedAction,
  });

  final String orderId;
  final String category;
  final String? carrier;
  final String customerTier;
  final DateTime? promisedAt;
  final DateTime? latestEventAt;
  final String? latestStatus;
  final String? invoiceId;
  final num? contractedAmount;
  final num? billedAmount;
  final num financialImpact;
  final String rootCause;
  final String recommendedAction;
}

class ReadyToSendEmail {
  const ReadyToSendEmail({
    required this.kind,
    required this.recipient,
    required this.subject,
    required this.body,
    required this.referencedIds,
    required this.referencedAmounts,
  });

  final String kind;
  final String recipient;
  final String subject;
  final String body;
  final List<String> referencedIds;
  final List<num> referencedAmounts;
}

class GroundingCheckResult {
  const GroundingCheckResult({required this.verified, required this.issues});

  final bool verified;
  final List<String> issues;
}

class DiagnosisReport {
  const DiagnosisReport({
    required this.currencyCode,
    required this.isDemoData,
    required this.topExceptions,
    required this.emails,
    required this.groundingCheck,
  });

  final String currencyCode;
  final bool isDemoData;
  final List<DiagnosisItem> topExceptions;
  final List<ReadyToSendEmail> emails;
  final GroundingCheckResult groundingCheck;

  factory DiagnosisReport.fromSummary(DashboardSummary summary) {
    final currency = summary.currencyCode ?? 'USD';
    final money = NumberFormat.simpleCurrency(name: currency);
    final utcFmt = DateFormat("d MMM yyyy HH:mm 'UTC'");

    // Group order-linked exceptions by order to rank highest total impact first
    // and select distinct top 3 orders with full ERP + tracking + invoice data.
    final eligible = summary.criticalExceptions
        .where(
          (e) =>
              e.orderId != null &&
              e.recordDetails['erp'] is Map &&
              e.recordDetails['tracking'] is Map &&
              e.recordDetails['invoice'] is Map,
        )
        .toList();

    final byOrder = <String, List<CriticalExceptionSummary>>{};
    for (final ex in eligible) {
      byOrder.putIfAbsent(ex.orderId!, () => []).add(ex);
    }

    final rankedOrders = byOrder.entries.toList()
      ..sort((a, b) {
        final impactA = a.value.fold<num>(
          0,
          (sum, e) => sum + (e.financialImpact ?? 0),
        );
        final impactB = b.value.fold<num>(
          0,
          (sum, e) => sum + (e.financialImpact ?? 0),
        );
        final cmp = impactB.compareTo(impactA);
        return cmp != 0 ? cmp : a.key.compareTo(b.key);
      });

    final topItems = <DiagnosisItem>[];
    for (final entry in rankedOrders.take(3)) {
      final list = entry.value;
      final primary = list.first;
      final erp = Map<String, dynamic>.from(
        primary.recordDetails['erp'] as Map,
      );
      final tracking = Map<String, dynamic>.from(
        primary.recordDetails['tracking'] as Map,
      );
      final invoice = Map<String, dynamic>.from(
        primary.recordDetails['invoice'] as Map,
      );
      final categories = list.map((e) => e.category).toSet().toList()..sort();
      final totalImpact = list.fold<num>(
        0,
        (sum, e) => sum + (e.financialImpact ?? 0),
      );
      final promisedAt = _parseDate(erp['promised_delivery_at']);
      final latestAt = _parseDate(tracking['latest_event_at']);
      final contracted = _toNum(erp['contracted_shipping_amount']);
      final billed = _toNum(invoice['billed_amount']);
      final latestStatus = tracking['latest_status']?.toString();
      final carrier = tracking['carrier']?.toString() ?? primary.carrier;
      final tier = erp['customer_tier']?.toString() ?? 'Standard';
      final invoiceId = invoice['invoice_id']?.toString();

      final causeParts = <String>[];
      if (categories.contains('Stalled shipment') && latestAt != null) {
        causeParts.add(
          'No tracking update after ${utcFmt.format(latestAt.toUtc())}; shipment remains ${latestStatus ?? "in_transit"}.',
        );
      } else if (categories.contains('SLA breach') &&
          promisedAt != null &&
          latestAt != null) {
        final delayHours = latestAt.difference(promisedAt).inHours;
        causeParts.add(
          'Promised for ${utcFmt.format(promisedAt.toUtc())} but delivered at ${utcFmt.format(latestAt.toUtc())} (${delayHours}h late).',
        );
      }
      if (contracted != null && billed != null) {
        final diff = billed - contracted;
        if (diff > 0) {
          causeParts.add(
            'Invoice ${invoiceId ?? "N/A"} billed ${money.format(billed)} against ${money.format(contracted)} contracted (${money.format(diff)} overcharge).',
          );
        } else {
          causeParts.add(
            'Invoice ${invoiceId ?? "N/A"} billed ${money.format(billed)} against ${money.format(contracted)} contracted (no billing variance).',
          );
        }
      }

      final action = categories.contains('Billing overcharge')
          ? 'Submit a billing dispute to ${carrier ?? "the carrier"} for invoice ${invoiceId ?? entry.key} and confirm parcel status.'
          : categories.contains('Stalled shipment')
          ? 'Request an immediate location scan and updated ETA from ${carrier ?? "the carrier"}.'
          : 'Review late delivery root cause with ${carrier ?? "the carrier"} and proactively update the customer.';

      topItems.add(
        DiagnosisItem(
          orderId: entry.key,
          category: categories.join(' + '),
          carrier: carrier,
          customerTier: tier,
          promisedAt: promisedAt,
          latestEventAt: latestAt,
          latestStatus: latestStatus,
          invoiceId: invoiceId,
          contractedAmount: contracted,
          billedAmount: billed,
          financialImpact: totalImpact,
          rootCause: causeParts.join(' '),
          recommendedAction: action,
        ),
      );
    }

    // Pick first billing overcharge for carrier dispute email and first SLA
    // breach (or first top item) for customer update email.
    final emails = <ReadyToSendEmail>[];
    final billingEx = eligible.cast<CriticalExceptionSummary?>().firstWhere(
      (e) => e!.category == 'Billing overcharge',
      orElse: () => null,
    );
    if (billingEx != null) {
      final erp = Map<String, dynamic>.from(
        billingEx.recordDetails['erp'] as Map,
      );
      final invoice = Map<String, dynamic>.from(
        billingEx.recordDetails['invoice'] as Map,
      );
      final invoiceId = invoice['invoice_id']?.toString() ?? 'N/A';
      final contracted = _toNum(erp['contracted_shipping_amount']) ?? 0;
      final billed = _toNum(invoice['billed_amount']) ?? 0;
      final overcharge = billingEx.financialImpact ?? (billed - contracted);
      final carrier = billingEx.carrier ?? 'Carrier';
      final orderId = billingEx.orderId!;

      emails.add(
        ReadyToSendEmail(
          kind: 'Carrier dispute notice',
          recipient: '$carrier Billing Support',
          subject:
              'Dispute of ${money.format(overcharge)} overcharge on invoice $invoiceId',
          body:
              'Hello $carrier Billing Team,\n\n'
              'Please review invoice $invoiceId for order $orderId. '
              'Our contracted shipping rate is ${money.format(contracted)}, and invoice $invoiceId was billed at ${money.format(billed)}, '
              'a difference of ${money.format(overcharge)}.\n\n'
              'Please confirm the applicable rate card or issue a credit of ${money.format(overcharge)}. '
              'Order and invoice references are attached in our reconciliation queue.\n\n'
              'Thank you,\nSwiftShip Operations',
          referencedIds: [orderId, invoiceId],
          referencedAmounts: [contracted, billed, overcharge],
        ),
      );
    }

    final slaEx = eligible.cast<CriticalExceptionSummary?>().firstWhere(
      (e) => e!.category == 'SLA breach',
      orElse: () => eligible.isEmpty ? null : eligible.first,
    );
    if (slaEx != null) {
      final erp = Map<String, dynamic>.from(slaEx.recordDetails['erp'] as Map);
      final tracking = Map<String, dynamic>.from(
        slaEx.recordDetails['tracking'] as Map,
      );
      final invoice = Map<String, dynamic>.from(
        slaEx.recordDetails['invoice'] as Map,
      );
      final promisedAt = _parseDate(erp['promised_delivery_at']);
      final latestAt = _parseDate(tracking['latest_event_at']);
      final contracted = _toNum(erp['contracted_shipping_amount']) ?? 0;
      final billed = _toNum(invoice['billed_amount']) ?? 0;
      final invoiceId = invoice['invoice_id']?.toString() ?? 'N/A';
      final carrier =
          tracking['carrier']?.toString() ?? slaEx.carrier ?? 'our carrier';
      final orderId = slaEx.orderId!;
      final promisedStr = promisedAt != null
          ? utcFmt.format(promisedAt.toUtc())
          : 'unavailable';
      final deliveredStr = latestAt != null
          ? utcFmt.format(latestAt.toUtc())
          : 'unavailable';
      final delayStr = (promisedAt != null && latestAt != null)
          ? ' (${latestAt.difference(promisedAt).inHours} hours past the promised window)'
          : '';

      emails.add(
        ReadyToSendEmail(
          kind: 'Customer update',
          recipient: 'Customer Operations Contact ($orderId)',
          subject: 'Delivery update for order $orderId',
          body:
              'Hello,\n\n'
              'We are writing with an update on order $orderId. '
              'It was scheduled for delivery by $promisedStr, and $carrier recorded the latest event '
              '(${tracking['latest_status'] ?? 'update'}) on $deliveredStr$delayStr.\n\n'
              'For transparency, carrier invoice $invoiceId shows ${money.format(billed)} against a contracted rate of ${money.format(contracted)}. '
              'Our team is reviewing the service miss with $carrier and will share the resolution as soon as they respond.\n\n'
              'Thank you for your patience,\nSwiftShip Operations',
          referencedIds: [orderId, invoiceId],
          referencedAmounts: [contracted, billed],
        ),
      );
    }

    final grounding = _runGroundingCheck(
      summary: summary,
      topItems: topItems,
      emails: emails,
    );

    return DiagnosisReport(
      currencyCode: currency,
      isDemoData: summary.isDemoData,
      topExceptions: List.unmodifiable(topItems),
      emails: List.unmodifiable(emails),
      groundingCheck: grounding,
    );
  }
}

GroundingCheckResult _runGroundingCheck({
  required DashboardSummary summary,
  required List<DiagnosisItem> topItems,
  required List<ReadyToSendEmail> emails,
}) {
  final knownOrderIds = summary.criticalExceptions
      .map((e) => e.orderId)
      .whereType<String>()
      .toSet();
  final knownInvoiceIds = <String>{};
  final orderAmounts = <String, Set<num>>{};

  for (final ex in summary.criticalExceptions) {
    final orderId = ex.orderId;
    if (orderId == null) continue;
    final amounts = orderAmounts.putIfAbsent(orderId, () => <num>{});
    if (ex.financialImpact != null) amounts.add(ex.financialImpact!);
    final erp = ex.recordDetails['erp'];
    if (erp is Map) {
      final c = _toNum(erp['contracted_shipping_amount']);
      if (c != null) amounts.add(c);
    }
    final inv = ex.recordDetails['invoice'];
    if (inv is Map) {
      final id = inv['invoice_id']?.toString();
      if (id != null) knownInvoiceIds.add(id);
      final b = _toNum(inv['billed_amount']);
      if (b != null) amounts.add(b);
    }
  }

  final issues = <String>[];
  for (final item in topItems) {
    if (!knownOrderIds.contains(item.orderId)) {
      issues.add('Order ID ${item.orderId} not found in database response.');
    }
    if (item.invoiceId != null && !knownInvoiceIds.contains(item.invoiceId)) {
      issues.add(
        'Invoice ID ${item.invoiceId} not found in database response.',
      );
    }
  }

  for (final email in emails) {
    for (final id in email.referencedIds) {
      if (!knownOrderIds.contains(id) && !knownInvoiceIds.contains(id)) {
        issues.add('${email.kind} references unknown ID: $id.');
      }
    }
    final matchedOrder = email.referencedIds.firstWhere(
      knownOrderIds.contains,
      orElse: () => '',
    );
    final allowed = orderAmounts[matchedOrder] ?? const <num>{};
    for (final amt in email.referencedAmounts) {
      final matches = allowed.any(
        (candidate) => (candidate - amt).abs() < 0.01,
      );
      if (!matches) {
        issues.add(
          '${email.kind} amount $amt does not match database records for $matchedOrder.',
        );
      }
    }
  }

  return GroundingCheckResult(verified: issues.isEmpty, issues: issues);
}

DateTime? _parseDate(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

num? _toNum(Object? value) => value is num ? value : num.tryParse('$value');
