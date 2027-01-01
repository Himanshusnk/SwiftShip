import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/app_providers.dart';
import '../data/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => SupabaseAuthRepository(ref.watch(supabaseClientProvider)),
);

final authStateProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(authRepositoryProvider).onAuthStateChange,
);

final currentSessionProvider = Provider<Session?>((ref) {
  final authState = ref.watch(authStateProvider).asData?.value;
  if (authState != null) return authState.session;
  return ref.watch(authRepositoryProvider).currentSession;
});

final currentUserProvider = Provider<User?>((ref) {
  final session = ref.watch(currentSessionProvider);
  if (session != null) return session.user;
  return ref.watch(authRepositoryProvider).currentUser;
});

final isAuthenticatedProvider = Provider<bool>(
  (ref) => ref.watch(currentSessionProvider) != null,
);
