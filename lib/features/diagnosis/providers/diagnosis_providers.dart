import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../overview/providers/overview_providers.dart';
import '../domain/diagnosis_report.dart';

/// Deterministically derives root-cause diagnosis and ready-to-send emails
/// directly from the cached overview reporting contract (no duplicate RPCs).
final diagnosisReportProvider = Provider<AsyncValue<DiagnosisReport>>((ref) {
  final summaryAsync = ref.watch(overviewDashboardProvider);
  return summaryAsync.whenData(DiagnosisReport.fromSummary);
});
