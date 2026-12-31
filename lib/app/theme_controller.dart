import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

class ThemeModeController extends Notifier<ThemeMode> {
  static const _preferenceKey = 'swiftship.theme_mode';
  bool _selectionMade = false;

  @override
  ThemeMode build() {
    unawaited(_restore());
    return ThemeMode.system;
  }

  Future<void> select(ThemeMode mode) async {
    _selectionMade = true;
    state = mode;
    try {
      await SharedPreferencesAsync().setString(_preferenceKey, mode.name);
    } on Object {
      // Keep the current-session choice if browser storage is unavailable.
    }
  }

  Future<void> _restore() async {
    try {
      final saved = await SharedPreferencesAsync().getString(_preferenceKey);
      if (_selectionMade || saved == null) return;
      state = ThemeMode.values.firstWhere(
        (mode) => mode.name == saved,
        orElse: () => ThemeMode.system,
      );
    } on Object {
      // System mode remains the safe default when browser storage is unavailable.
    }
  }
}
