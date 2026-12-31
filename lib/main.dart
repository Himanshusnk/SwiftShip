import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/app_providers.dart';
import 'config/environment.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Object? supabaseStartupError;
  if (Environment.isSupabaseConfigured) {
    try {
      await Supabase.initialize(
        url: Environment.supabaseUrl,
        publishableKey: Environment.supabasePublishableKey,
      );
    } on Object catch (error) {
      supabaseStartupError = error;
    }
  }

  runApp(
    ProviderScope(
      overrides: [
        supabaseStartupErrorProvider.overrideWithValue(supabaseStartupError),
      ],
      child: const SwiftShipApp(),
    ),
  );
}
