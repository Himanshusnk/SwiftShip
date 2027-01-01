import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exception.dart';

abstract interface class AuthRepository {
  bool get isConfigured;
  Session? get currentSession;
  User? get currentUser;
  Stream<AuthState> get onAuthStateChange;

  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  });

  Future<AuthResponse> signUp({
    required String email,
    required String password,
  });

  Future<void> resetPasswordForEmail(String email);

  Future<void> signOut();
}

class SupabaseAuthRepository implements AuthRepository {
  const SupabaseAuthRepository(this._client);

  final SupabaseClient? _client;

  @override
  bool get isConfigured => _client != null;

  @override
  Session? get currentSession => _client?.auth.currentSession;

  @override
  User? get currentUser => _client?.auth.currentUser;

  @override
  Stream<AuthState> get onAuthStateChange =>
      _client?.auth.onAuthStateChange ?? const Stream.empty();

  SupabaseClient get _requireClient {
    final client = _client;
    if (client == null) {
      throw const ConfigurationException(
        'Supabase Auth is unavailable because Supabase environment variables are not configured.',
      );
    }
    return client;
  }

  @override
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) async {
    try {
      return await _requireClient.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } on AuthException catch (error) {
      throw AppAuthException(error.message, cause: error);
    } on AppException {
      rethrow;
    } on Object catch (error) {
      throw AppAuthException(
        'Sign-in failed. Check your connection and try again.',
        cause: error,
      );
    }
  }

  @override
  Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) async {
    try {
      return await _requireClient.auth.signUp(
        email: email.trim(),
        password: password,
      );
    } on AuthException catch (error) {
      throw AppAuthException(error.message, cause: error);
    } on AppException {
      rethrow;
    } on Object catch (error) {
      throw AppAuthException(
        'Account creation failed. Check your details and try again.',
        cause: error,
      );
    }
  }

  @override
  Future<void> resetPasswordForEmail(String email) async {
    try {
      await _requireClient.auth.resetPasswordForEmail(email.trim());
    } on AuthException catch (error) {
      throw AppAuthException(error.message, cause: error);
    } on AppException {
      rethrow;
    } on Object catch (error) {
      throw AppAuthException(
        'Could not send password reset email. Try again later.',
        cause: error,
      );
    }
  }

  @override
  Future<void> signOut() async {
    final client = _client;
    if (client == null) return;
    try {
      await client.auth.signOut();
    } on AuthException catch (error) {
      throw AppAuthException(error.message, cause: error);
    } on Object catch (error) {
      throw AppAuthException(
        'Sign-out failed. Please try again.',
        cause: error,
      );
    }
  }
}
