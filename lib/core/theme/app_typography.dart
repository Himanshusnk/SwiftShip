import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppTypography {
  static TextTheme textTheme(AppPalette palette) => TextTheme(
    headlineSmall: TextStyle(
      fontSize: 24,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: palette.text,
    ),
    titleMedium: TextStyle(
      fontSize: 15,
      height: 1.4,
      fontWeight: FontWeight.w600,
      color: palette.text,
    ),
    bodyMedium: TextStyle(fontSize: 14, height: 1.5, color: palette.text),
    bodySmall: TextStyle(fontSize: 12, height: 1.45, color: palette.textMuted),
  );
}
