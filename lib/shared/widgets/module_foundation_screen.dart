import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import 'status_badge.dart';

class ModuleFoundationScreen extends StatelessWidget {
  const ModuleFoundationScreen({required this.module, super.key});

  final AppModule module;

  @override
  Widget build(BuildContext context) {
    final dataSource = switch (module) {
      AppModule.overview => 'overview_dashboard RPC',
      AppModule.exceptions => 'authorized exception queue query',
      AppModule.reconciliation => 'reconciliation status and run RPCs',
      AppModule.ingestion => 'secured ingestion endpoint',
      AppModule.quarantine => 'authorized quarantine query',
      AppModule.diagnosis => 'authorized diagnosis RPC',
      AppModule.auditLog => 'append-only audit query',
      AppModule.settings => 'local browser preference storage',
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                module.label,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 5),
              Text(
                module.description,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppPalette.of(context).textMuted,
                ),
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppPalette.of(context).primarySoft,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          module.icon,
                          color: AppPalette.of(context).primary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Database access is not available',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                ),
                                const StatusBadge(
                                  label: 'NOT CONNECTED',
                                  tone: StatusTone.warning,
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            Text(
                              'This workspace does not have an approved, deployed read contract for this module. No records or actions are simulated.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Required data boundary',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              dataSource,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: AppPalette.of(context).text,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Access and data safety',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Operational tables are protected by row-level security. This public application must use a narrowly scoped database contract before showing shipment, customer, billing, or audit details.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppPalette.of(context).textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
