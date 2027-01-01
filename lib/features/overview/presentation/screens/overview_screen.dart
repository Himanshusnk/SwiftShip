import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/exception_records_dialog.dart';
import '../../../operations/providers/operations_providers.dart';
import '../../../reconciliation/providers/reconciliation_providers.dart';
import '../../domain/dashboard_summary.dart';
import '../../providers/overview_providers.dart';

class OverviewScreen extends ConsumerStatefulWidget {
  const OverviewScreen({super.key});

  @override
  ConsumerState<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends ConsumerState<OverviewScreen> {
  String? _carrierFilter;
  String? _tierFilter;
  String? _exceptionFilter;
  bool _simulating = false;

  Future<void> _simulateDirtyFeed() async {
    setState(() => _simulating = true);
    try {
      final result = await ref
          .read(operationsRepositoryProvider)
          .simulateDirtyFeed();
      ref.invalidate(overviewDashboardProvider);
      ref.invalidate(reconciliationDashboardProvider);
      ref.invalidate(quarantineRecordsProvider);
      ref.invalidate(auditLogsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(
            'Batch ${result.batchKey}: normalized ${result.normalizedOrderId} (${result.renamedColumn}), ignored ${result.duplicatesIgnored} duplicate webhook, quarantined ${result.quarantinedCount} malformed/orphan rows.',
          ),
        ),
      );
    } on AppException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _simulating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final summary = ref.watch(overviewDashboardProvider);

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
                          'Operational overview',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'A current view of delivery performance and financial risk.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: AppPalette.of(context).textMuted,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _simulating ? null : _simulateDirtyFeed,
                        icon: _simulating
                            ? const SizedBox.square(
                                dimension: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.bolt_outlined, size: 18),
                        label: const Text('Simulate dirty feed'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            ref.invalidate(overviewDashboardProvider),
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Refresh'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              summary.when(
                loading: () => const _DataNotice.loading(),
                error: (error, stackTrace) => const _DataNotice.unavailable(),
                data: (data) => data.isDemoData
                    ? const _DataNotice.demo()
                    : const SizedBox.shrink(),
              ),
              summary.when(
                loading: () => const SizedBox.shrink(),
                error: (error, stackTrace) => const SizedBox.shrink(),
                data: (data) => Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _DashboardFilters(
                    carriers: data.carrierExposure
                        .map((value) => value.label)
                        .toList(growable: false),
                    tiers: data.slaByTier
                        .map((value) => value.label)
                        .toList(growable: false),
                    categories: data.exceptionExposure
                        .map((value) => value.label)
                        .toList(growable: false),
                    carrier: _carrierFilter,
                    tier: _tierFilter,
                    category: _exceptionFilter,
                    onCarrierChanged: (value) =>
                        setState(() => _carrierFilter = value),
                    onTierChanged: (value) =>
                        setState(() => _tierFilter = value),
                    onCategoryChanged: (value) =>
                        setState(() => _exceptionFilter = value),
                    onClear:
                        (_carrierFilter == null &&
                            _tierFilter == null &&
                            _exceptionFilter == null)
                        ? null
                        : () => setState(() {
                            _carrierFilter = null;
                            _tierFilter = null;
                            _exceptionFilter = null;
                          }),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              summary.when(
                loading: () => const _KpiGrid.loading(),
                error: (error, stackTrace) => const _KpiGrid.empty(),
                data: (data) => _KpiGrid(data: data),
              ),
              const SizedBox(height: 16),
              summary.when(
                loading: () => const _LoadingSection(height: 300),
                error: (error, stackTrace) => const _TwoColumnSection(
                  left: _DataCard(
                    title: 'Financial exposure by exception type',
                    subtitle: 'Calculated and returned by PostgreSQL',
                    child: _ChartUnavailable(),
                  ),
                  right: _DataCard(
                    title: 'Carrier performance',
                    subtitle: 'Exposure returned by carrier',
                    child: _ChartUnavailable(),
                  ),
                ),
                data: (data) => _TwoColumnSection(
                  left: _DataCard(
                    title: 'Financial exposure by exception type',
                    subtitle: 'Calculated and returned by PostgreSQL',
                    child: _AmountBreakdown(
                      values: data.exceptionExposure
                          .where(
                            (value) =>
                                _exceptionFilter == null ||
                                value.label == _exceptionFilter,
                          )
                          .toList(growable: false),
                      currencyCode: data.currencyCode,
                    ),
                  ),
                  right: _DataCard(
                    title: 'Carrier performance',
                    subtitle: 'Exposure returned by carrier',
                    child: _AmountBreakdown(
                      values: data.carrierExposure
                          .where(
                            (value) =>
                                _carrierFilter == null ||
                                value.label == _carrierFilter,
                          )
                          .toList(growable: false),
                      currencyCode: data.currencyCode,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              summary.when(
                loading: () => const _LoadingSection(height: 270),
                error: (error, stackTrace) => const _TwoColumnSection(
                  left: _DataCard(
                    title: 'SLA performance by customer tier',
                    subtitle: 'Breach rate supplied by PostgreSQL',
                    child: _ChartUnavailable(),
                  ),
                  right: _DataCard(
                    title: 'Top improvement opportunities',
                    subtitle: 'Ranked by PostgreSQL using approved rules',
                    child: _ChartUnavailable(),
                  ),
                ),
                data: (data) => _TwoColumnSection(
                  left: _DataCard(
                    title: 'SLA performance by customer tier',
                    subtitle: 'Breach rate supplied by PostgreSQL',
                    child: _RateBreakdown(
                      values: data.slaByTier
                          .where(
                            (value) =>
                                _tierFilter == null ||
                                value.label == _tierFilter,
                          )
                          .toList(growable: false),
                    ),
                  ),
                  right: _DataCard(
                    title: 'Top improvement opportunities',
                    subtitle: 'Ranked by PostgreSQL using approved rules',
                    child: _OpportunityList(
                      values: data.opportunities,
                      currencyCode: data.currencyCode,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              summary.when(
                loading: () => const _LoadingSection(height: 240),
                error: (error, stackTrace) => const _DataCard(
                  title: 'Critical exceptions',
                  subtitle: 'Recent high-priority items returned by PostgreSQL',
                  child: _ChartUnavailable(),
                ),
                data: (data) => _DataCard(
                  title: 'Critical exceptions',
                  subtitle: 'Recent high-priority items returned by PostgreSQL',
                  child: _CriticalExceptionList(
                    values: data.criticalExceptions
                        .where(
                          (value) =>
                              (_carrierFilter == null ||
                                  value.carrier == _carrierFilter) &&
                              (_tierFilter == null ||
                                  _exceptionTier(value) == _tierFilter) &&
                              (_exceptionFilter == null ||
                                  value.category == _exceptionFilter),
                        )
                        .toList(growable: false),
                    currencyCode: data.currencyCode,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              summary.when(
                data: (data) => Text(
                  data.asOf == null
                      ? 'Values are returned by the configured reporting contract.'
                      : 'Reporting data as of ${DateFormat.yMMMd().add_jm().format(data.asOf!.toLocal())}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                loading: () => const SizedBox.shrink(),
                error: (error, stackTrace) => const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardFilters extends StatelessWidget {
  const _DashboardFilters({
    required this.carriers,
    required this.tiers,
    required this.categories,
    required this.carrier,
    required this.tier,
    required this.category,
    required this.onCarrierChanged,
    required this.onTierChanged,
    required this.onCategoryChanged,
    this.onClear,
  });

  final List<String> carriers;
  final List<String> tiers;
  final List<String> categories;
  final String? carrier;
  final String? tier;
  final String? category;
  final ValueChanged<String?> onCarrierChanged;
  final ValueChanged<String?> onTierChanged;
  final ValueChanged<String?> onCategoryChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _filterDropdown(
            'Carrier',
            carrier,
            carriers,
            'All carriers',
            onCarrierChanged,
          ),
          _filterDropdown(
            'Customer tier',
            tier,
            tiers,
            'All tiers',
            onTierChanged,
          ),
          _filterDropdown(
            'Exception type',
            category,
            categories,
            'All exceptions',
            onCategoryChanged,
          ),
          if (onClear != null)
            TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.clear, size: 16),
              label: const Text('Clear'),
            ),
        ],
      ),
    ),
  );

  Widget _filterDropdown(
    String label,
    String? selected,
    List<String> options,
    String allLabel,
    ValueChanged<String?> onChanged,
  ) => SizedBox(
    width: 210,
    child: DropdownButtonFormField<String?>(
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, isDense: true),
      items: [
        DropdownMenuItem<String?>(value: null, child: Text(allLabel)),
        for (final option in options)
          DropdownMenuItem<String?>(value: option, child: Text(option)),
      ],
      onChanged: onChanged,
    ),
  );
}

class _DataNotice extends StatelessWidget {
  const _DataNotice.loading() : loading = true, demo = false;
  const _DataNotice.unavailable() : loading = false, demo = false;
  const _DataNotice.demo() : loading = false, demo = true;

  final bool loading;
  final bool demo;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: loading
          ? AppPalette.of(context).infoSurface
          : AppPalette.of(context).warningSurface,
      border: Border.all(
        color: loading
            ? AppPalette.of(context).infoBorder
            : AppPalette.of(context).warningBorder,
      ),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Row(
      children: [
        if (loading)
          const SizedBox.square(
            dimension: 17,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else
          Icon(
            Icons.info_outline,
            size: 18,
            color: AppPalette.of(context).warning,
          ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            loading
                ? 'Loading the database reporting summary…'
                : demo
                ? 'Showing deterministic assignment demo data: 60 orders, 240 tracking events, 60 invoices, and 4 quarantined source rows. Provide Supabase build variables to connect live reporting.'
                : 'No authorized dashboard data is available. Check Supabase configuration, the overview_dashboard RPC, and its anonymous read policy.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppPalette.of(context).text),
          ),
        ),
      ],
    ),
  );
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({this.data}) : loading = false;
  const _KpiGrid.loading() : data = null, loading = true;
  const _KpiGrid.empty() : data = null, loading = false;

  final DashboardSummary? data;
  final bool loading;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 1120
          ? 4
          : constraints.maxWidth >= 650
          ? 2
          : 1;
      const gap = 12.0;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      final currency = data?.currencyCode;
      final values = [
        _KpiData(
          'Total financial exposure',
          _money(data?.totalExposure, currency),
          'Server-calculated operational risk',
          Icons.account_balance_wallet_outlined,
          AppPalette.of(context).critical,
        ),
        _KpiData(
          'SLA breach rate',
          _percent(data?.slaBreachRate),
          'Across eligible shipments',
          Icons.schedule_outlined,
          AppPalette.of(context).warning,
        ),
        _KpiData(
          'Billing overcharges',
          _money(data?.billingOvercharges, currency),
          'Compared with contract terms',
          Icons.receipt_long_outlined,
          AppPalette.of(context).primary,
        ),
        _KpiData(
          'Quarantined records',
          data?.quarantinedRecords?.toString() ?? '—',
          'Awaiting data review',
          Icons.inventory_2_outlined,
          AppPalette.of(context).warning,
        ),
      ];

      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final item in values)
            SizedBox(
              width: width,
              child: _KpiCard(item: item, loading: loading),
            ),
        ],
      );
    },
  );
}

class _KpiData {
  const _KpiData(this.label, this.value, this.detail, this.icon, this.color);

  final String label;
  final String value;
  final String detail;
  final IconData icon;
  final Color color;
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.item, required this.loading});

  final _KpiData item;
  final bool loading;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.label,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(item.icon, color: item.color, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (loading)
            const SizedBox(
              height: 30,
              width: 88,
              child: LinearProgressIndicator(),
            )
          else
            Text(
              item.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontSize: 26,
                fontWeight: FontWeight.w700,
              ),
            ),
          const SizedBox(height: 5),
          Text(item.detail, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}

class _TwoColumnSection extends StatelessWidget {
  const _TwoColumnSection({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 900) {
        return Column(children: [left, const SizedBox(height: 14), right]);
      }
      final width = (constraints.maxWidth - 14) / 2;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: width, child: left),
          const SizedBox(width: 14),
          SizedBox(width: width, child: right),
        ],
      );
    },
  );
}

class _DataCard extends StatelessWidget {
  const _DataCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 3),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 14),
          child,
        ],
      ),
    ),
  );
}

class _AmountBreakdown extends StatelessWidget {
  const _AmountBreakdown({required this.values, required this.currencyCode});

  final List<DashboardAmount> values;
  final String? currencyCode;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const _ChartUnavailable();
    final visible = values.take(5).toList(growable: false);
    final maximum = visible
        .map((item) => item.amount.abs())
        .fold<num>(0, (previous, value) => value > previous ? value : previous);
    return Column(
      children: [
        SizedBox(
          height: 170,
          child: BarChart(
            BarChartData(
              maxY: maximum == 0 ? 1.0 : maximum.toDouble() * 1.15,
              minY: 0,
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) => FlLine(
                  color: AppPalette.of(context).border,
                  strokeWidth: 1,
                  dashArray: [4, 4],
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: const FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              barGroups: [
                for (var index = 0; index < visible.length; index++)
                  BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: visible[index].amount.toDouble(),
                        width: 22,
                        color: AppPalette.of(context).primary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (final item in visible)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _money(item.amount, currencyCode),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppPalette.of(context).text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RateBreakdown extends StatelessWidget {
  const _RateBreakdown({required this.values});

  final List<DashboardRate> values;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const _ChartUnavailable();
    return Column(
      children: [
        for (final item in values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    item.label,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: LinearProgressIndicator(
                    value: (item.rate / 100).clamp(0, 1).toDouble(),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    backgroundColor: AppPalette.of(context).border,
                    color: AppPalette.of(context).warning,
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 48,
                  child: Text(
                    _percent(item.rate),
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _OpportunityList extends StatelessWidget {
  const _OpportunityList({required this.values, required this.currencyCode});

  final List<ImprovementOpportunity> values;
  final String? currencyCode;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const _ChartUnavailable();
    return Column(
      children: [
        for (var index = 0; index < values.take(3).length; index++)
          _OpportunityRow(
            index: index + 1,
            value: values[index],
            currencyCode: currencyCode,
          ),
      ],
    );
  }
}

class _OpportunityRow extends StatelessWidget {
  const _OpportunityRow({
    required this.index,
    required this.value,
    required this.currencyCode,
  });

  final int index;
  final ImprovementOpportunity value;
  final String? currencyCode;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 25,
          height: 25,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppPalette.of(context).primarySoft,
            shape: BoxShape.circle,
          ),
          child: Text(
            '$index',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppPalette.of(context).primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value.title,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              if (value.description.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  value.description,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        if (value.estimatedValue != null) ...[
          const SizedBox(width: 8),
          Text(
            _money(value.estimatedValue, currencyCode),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppPalette.of(context).success,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    ),
  );
}

class _CriticalExceptionList extends StatelessWidget {
  const _CriticalExceptionList({
    required this.values,
    required this.currencyCode,
  });

  final List<CriticalExceptionSummary> values;
  final String? currencyCode;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const _ChartUnavailable();
    return Column(
      children: [
        for (final exception in values)
          InkWell(
            borderRadius: BorderRadius.circular(7),
            onTap: () => showExceptionRecordsDialog(
              context,
              exception,
              currencyCode: currencyCode,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline,
                    color: AppPalette.of(context).critical,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exception.category,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          [
                            if (exception.orderId != null)
                              'Order ${exception.orderId}',
                            if (exception.carrier != null) exception.carrier!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _StateChip(status: exception.status),
                  const SizedBox(width: 16),
                  Text(
                    _money(exception.financialImpact, currencyCode),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppPalette.of(context).text,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

String? _exceptionTier(CriticalExceptionSummary exception) {
  final erp = exception.recordDetails['erp'];
  if (erp is! Map) return null;
  final tier = erp['customer_tier'];
  return tier is String ? tier : null;
}

class _StateChip extends StatelessWidget {
  const _StateChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: AppPalette.of(context).warning.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      status.replaceAll('_', ' '),
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: AppPalette.of(context).warning,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _ChartUnavailable extends StatelessWidget {
  const _ChartUnavailable();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 152,
    child: EmptyState(
      title: 'No reporting data available',
      message:
          'Values appear when the approved database contract returns them.',
    ),
  );
}

class _LoadingSection extends StatelessWidget {
  const _LoadingSection({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Card(
    child: SizedBox(
      height: height,
      child: const Center(
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    ),
  );
}

String _money(num? value, String? currencyCode) =>
    value == null || currencyCode == null
    ? '—'
    : NumberFormat.simpleCurrency(name: currencyCode).format(value);

String _percent(num? value) =>
    value == null ? '—' : '${value.toStringAsFixed(1)}%';
