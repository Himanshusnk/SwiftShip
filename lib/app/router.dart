import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../features/ingestion/presentation/screens/ingestion_screen.dart';
import '../features/exceptions/presentation/screens/exceptions_screen.dart';
import '../features/reconciliation/presentation/screens/reconciliation_screen.dart';
import '../shared/layouts/responsive_layout.dart';
import '../features/overview/presentation/screens/overview_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import '../shared/widgets/module_foundation_screen.dart';

enum AppModule {
  overview(
    'Overview',
    '/',
    Icons.space_dashboard_outlined,
    'Financial exposure, service levels and operational risk.',
  ),
  exceptions(
    'Exceptions',
    '/exceptions',
    Icons.report_problem_outlined,
    'Investigate shipment, invoice and service-level discrepancies.',
  ),
  reconciliation(
    'Reconciliation',
    '/reconciliation',
    Icons.compare_arrows,
    'Compare ERP orders, carrier events and billed records.',
  ),
  ingestion(
    'Data Ingestion',
    '/ingestion',
    Icons.upload_file_outlined,
    'Bring source files into the controlled ingestion pipeline.',
  ),
  quarantine(
    'Quarantine',
    '/quarantine',
    Icons.inventory_2_outlined,
    'Review source rows that could not be safely normalized.',
  ),
  diagnosis(
    'Diagnosis',
    '/diagnosis',
    Icons.manage_search_outlined,
    'Review database-backed root causes and recommended actions.',
  ),
  auditLog(
    'Audit Log',
    '/audit-log',
    Icons.history_outlined,
    'Review append-only operational activity and changes.',
  ),
  settings(
    'Settings',
    '/settings',
    Icons.settings_outlined,
    'Application preferences and display options.',
  );

  const AppModule(this.label, this.path, this.icon, this.description);

  final String label;
  final String path;
  final IconData icon;
  final String description;
}

GoRouter createAppRouter() => GoRouter(
  routes: [
    ShellRoute(
      builder: (context, state, child) =>
          ResponsiveLayout(location: state.uri.path, child: child),
      routes: [
        for (final module in AppModule.values)
          GoRoute(
            path: module.path,
            pageBuilder: (context, state) => NoTransitionPage(
              child: module == AppModule.overview
                  ? const OverviewScreen()
                  : module == AppModule.settings
                  ? const SettingsScreen()
                  : module == AppModule.ingestion
                  ? const IngestionScreen()
                  : module == AppModule.exceptions
                  ? const ExceptionsScreen()
                  : module == AppModule.reconciliation
                  ? const ReconciliationScreen()
                  : ModuleFoundationScreen(module: module),
            ),
          ),
      ],
    ),
  ],
  errorBuilder: (context, state) =>
      Scaffold(body: Center(child: Text('Page not found: ${state.uri.path}'))),
);
