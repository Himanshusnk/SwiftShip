import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/environment.dart';
import '../data/datasources/supabase_datasource.dart';
import '../features/auth/providers/auth_providers.dart';
import 'router.dart';

final supabaseStartupErrorProvider = Provider<Object?>((ref) => null);

class AppConfiguration {
  const AppConfiguration({
    required this.supabaseUrl,
    required this.publishableKey,
  });

  final String supabaseUrl;
  final String publishableKey;

  bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && publishableKey.isNotEmpty;
}

final appConfigurationProvider = Provider<AppConfiguration>(
  (ref) => const AppConfiguration(
    supabaseUrl: Environment.supabaseUrl,
    publishableKey: Environment.supabasePublishableKey,
  ),
);

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  final configuration = ref.watch(appConfigurationProvider);
  if (!configuration.isSupabaseConfigured) return null;

  if (ref.watch(supabaseStartupErrorProvider) != null) return null;
  return Supabase.instance.client;
});

final supabaseDatasourceProvider = Provider<SupabaseDatasource>(
  (ref) => SupabaseDatasource(ref.watch(supabaseClientProvider)),
);

final appRouterProvider = Provider<GoRouter>((ref) {
  final authRepository = ref.watch(authRepositoryProvider);
  final refreshListenable = GoRouterRefreshStream(
    authRepository.onAuthStateChange,
  );
  final router = createAppRouter(
    authRepository: authRepository,
    refreshListenable: refreshListenable,
  );
  ref.onDispose(() {
    router.dispose();
    refreshListenable.dispose();
  });
  return router;
});
