import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/data/auth_repository.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/diagnosis/presentation/screens/diagnosis_screen.dart';
import '../features/exceptions/presentation/screens/exceptions_screen.dart';
import '../features/ingestion/presentation/screens/ingestion_screen.dart';
import '../features/overview/presentation/screens/overview_screen.dart';
import '../features/quarantine/presentation/screens/quarantine_screen.dart';
import '../features/reconciliation/presentation/screens/reconciliation_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import '../shared/layouts/responsive_layout.dart';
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
  diagnosis(
    'Diagnosis',
    '/diagnosis',
    Icons.manage_search_outlined,
    'Root causes for top exceptions and verified ready-to-send emails.',
  ),
  ingestion(
    'Data Ingestion',
    '/ingestion',
    Icons.upload_file_outlined,
    'Bring source files into the controlled ingestion pipeline.',
    requiresAuth: true,
  ),
  quarantine(
    'Quarantine',
    '/quarantine',
    Icons.inventory_2_outlined,
    'Review source rows that could not be safely normalized.',
    requiresAuth: true,
  ),
  auditLog(
    'Audit Log',
    '/audit-log',
    Icons.history_outlined,
    'Review append-only operational activity and changes.',
    requiresAuth: true,
  ),
  settings(
    'Settings',
    '/settings',
    Icons.settings_outlined,
    'Application preferences and display options.',
  );

  const AppModule(
    this.label,
    this.path,
    this.icon,
    this.description, {
    this.requiresAuth = false,
  });

  final String label;
  final String path;
  final IconData icon;
  final String description;
  final bool requiresAuth;

  static const loginPath = '/login';

  static final Set<String> protectedPaths = {
    for (final module in AppModule.values)
      if (module.requiresAuth) module.path,
  };
}

class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}

String? _safeRedirectTarget(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  if (!raw.startsWith('/') || raw.startsWith('//')) return null;
  if (raw == AppModule.loginPath || raw.startsWith('${AppModule.loginPath}?')) {
    return null;
  }
  return raw;
}

GoRouter createAppRouter({
  AuthRepository? authRepository,
  Listenable? refreshListenable,
}) => GoRouter(
  refreshListenable: refreshListenable,
  redirect: (context, state) {
    final location = state.matchedLocation;
    final isAuthenticated = authRepository?.currentSession != null;
    final isProtected = AppModule.protectedPaths.contains(location);
    final isLoginPage = location == AppModule.loginPath;

    if (isProtected && !isAuthenticated) {
      final from = Uri.encodeQueryComponent(state.uri.toString());
      return '${AppModule.loginPath}?from=$from';
    }

    if (isLoginPage && isAuthenticated) {
      return _safeRedirectTarget(state.uri.queryParameters['from']) ??
          AppModule.overview.path;
    }

    return null;
  },
  routes: [
    ShellRoute(
      builder: (context, state, child) =>
          ResponsiveLayout(location: state.uri.path, child: child),
      routes: [
        GoRoute(
          path: AppModule.loginPath,
          pageBuilder: (context, state) => NoTransitionPage(
            child: LoginScreen(
              redirectTo: _safeRedirectTarget(
                state.uri.queryParameters['from'],
              ),
            ),
          ),
        ),
        for (final module in AppModule.values)
          GoRoute(
            path: module.path,
            pageBuilder: (context, state) => NoTransitionPage(
              child: switch (module) {
                AppModule.overview => const OverviewScreen(),
                AppModule.exceptions => const ExceptionsScreen(),
                AppModule.reconciliation => const ReconciliationScreen(),
                AppModule.diagnosis => const DiagnosisScreen(),
                AppModule.ingestion => const IngestionScreen(),
                AppModule.quarantine => const QuarantineScreen(),
                AppModule.settings => const SettingsScreen(),
                AppModule.auditLog => ModuleFoundationScreen(module: module),
              },
            ),
          ),
      ],
    ),
  ],
  errorBuilder: (context, state) =>
      Scaffold(body: Center(child: Text('Page not found: ${state.uri.path}'))),
);
