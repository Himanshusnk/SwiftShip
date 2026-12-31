import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/app_exception.dart';

class SupabaseDatasource {
  const SupabaseDatasource(this._client);

  final SupabaseClient? _client;

  SupabaseClient get client {
    if (_client == null) {
      throw const ConfigurationException(
        'Supabase client configuration is missing.',
      );
    }
    return _client;
  }
}
