import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/status_badge.dart';
import '../../../overview/providers/overview_providers.dart';
import '../../domain/diagnosis_report.dart';
import '../../providers/diagnosis_providers.dart';

class DiagnosisScreen extends ConsumerWidget {
  const DiagnosisScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(diagnosisReportProvider);
    final palette = AppPalette.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Diagnosis & customer emails',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Plain-English root causes for the top 3 exceptions and ready-to-send emails grounded in database values.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: palette.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () => ref.invalidate(overviewDashboardProvider),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              reportAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (error, stack) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'Diagnosis data is unavailable. Check the Supabase connection and overview_dashboard RPC.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
                data: (report) => _DiagnosisContent(report: report),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiagnosisContent extends StatelessWidget {
  const _DiagnosisContent({required this.report});

  final DiagnosisReport report;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final money = NumberFormat.simpleCurrency(name: report.currencyCode);
    final utcFmt = DateFormat("d MMM yyyy HH:mm 'UTC'");
    final check = report.groundingCheck;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: check.verified
                ? palette.success.withValues(alpha: 0.08)
                : palette.warningSurface,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: check.verified
                  ? palette.success.withValues(alpha: 0.3)
                  : palette.warningBorder,
            ),
          ),
          child: Row(
            children: [
              Icon(
                check.verified
                    ? Icons.verified_outlined
                    : Icons.warning_amber_outlined,
                size: 19,
                color: check.verified ? palette.success : palette.warning,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  check.verified
                      ? 'Grounding check passed: every order ID, invoice ID, and dollar figure below matches the ${report.isDemoData ? "synthetic demo" : "live Supabase"} reporting payload.'
                      : 'Grounding check flagged mismatches: ${check.issues.join(' ')}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.text),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Top 3 exceptions — root cause analysis',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        if (report.topExceptions.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('No exceptions with complete source records found.'),
            ),
          )
        else
          for (var i = 0; i < report.topExceptions.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: palette.primarySoft,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${i + 1}',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: palette.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${report.topExceptions[i].orderId} · ${report.topExceptions[i].category}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          StatusBadge(
                            label: money.format(
                              report.topExceptions[i].financialImpact,
                            ),
                            tone: StatusTone.critical,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          _fact(
                            context,
                            'Carrier',
                            report.topExceptions[i].carrier ?? '—',
                          ),
                          _fact(
                            context,
                            'Tier',
                            report.topExceptions[i].customerTier,
                          ),
                          _fact(
                            context,
                            'Promised',
                            report.topExceptions[i].promisedAt == null
                                ? '—'
                                : utcFmt.format(
                                    report.topExceptions[i].promisedAt!.toUtc(),
                                  ),
                          ),
                          _fact(
                            context,
                            'Latest event',
                            report.topExceptions[i].latestEventAt == null
                                ? '—'
                                : '${report.topExceptions[i].latestStatus ?? "event"} · ${utcFmt.format(report.topExceptions[i].latestEventAt!.toUtc())}',
                          ),
                          _fact(
                            context,
                            'Invoice vs contracted',
                            report.topExceptions[i].billedAmount == null ||
                                    report.topExceptions[i].contractedAmount ==
                                        null
                                ? '—'
                                : '${report.topExceptions[i].invoiceId ?? ""}: ${money.format(report.topExceptions[i].billedAmount)} vs ${money.format(report.topExceptions[i].contractedAmount)}',
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Root cause',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        report.topExceptions[i].rootCause,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Next step',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        report.topExceptions[i].recommendedAction,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        const SizedBox(height: 12),
        Text(
          'Ready-to-send emails',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        if (report.emails.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'No email drafts could be generated from current data.',
              ),
            ),
          )
        else
          for (final email in report.emails)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _EmailDraftCard(email: email),
            ),
      ],
    );
  }
}

class _EmailDraftCard extends StatelessWidget {
  const _EmailDraftCard({required this.email});

  final ReadyToSendEmail email;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final copyText =
        'To: ${email.recipient}\nSubject: ${email.subject}\n\n${email.body}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        email.kind,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'To: ${email.recipient}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: copyText));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${email.kind} copied.')),
                    );
                  },
                  icon: const Icon(Icons.copy_outlined, size: 16),
                  label: const Text('Copy email'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.canvas,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(
                    'Subject: ${email.subject}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SelectableText(
                    email.body,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _fact(BuildContext context, String label, String value) {
  final palette = AppPalette.of(context);
  return RichText(
    text: TextSpan(
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: palette.text),
      children: [
        TextSpan(
          text: '$label: ',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: palette.textMuted,
          ),
        ),
        TextSpan(text: value),
      ],
    ),
  );
}
