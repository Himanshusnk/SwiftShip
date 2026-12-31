import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  static const _lightPalette = AppPalette(
    canvas: Color(0xFFF6F8FB),
    surface: Color(0xFFFFFFFF),
    sidebar: Color(0xFF14233B),
    sidebarSelected: Color(0xFF243954),
    sidebarText: Color(0xFFFFFFFF),
    sidebarMuted: Color(0xFFB7C3D3),
    primary: Color(0xFF2563EB),
    primarySoft: Color(0xFFEAF1FF),
    text: Color(0xFF172338),
    textMuted: Color(0xFF65738A),
    border: Color(0xFFE3E8F0),
    success: Color(0xFF16845B),
    warning: Color(0xFF9A5B08),
    critical: Color(0xFFB42332),
    infoSurface: Color(0xFFEAF1FF),
    infoBorder: Color(0xFFD7E5FF),
    warningSurface: Color(0xFFFFF7E8),
    warningBorder: Color(0xFFF0D9AA),
  );

  static const _darkPalette = AppPalette(
    canvas: Color(0xFF10151E),
    surface: Color(0xFF181F2B),
    sidebar: Color(0xFF0C1119),
    sidebarSelected: Color(0xFF233148),
    sidebarText: Color(0xFFE7ECF4),
    sidebarMuted: Color(0xFF9EACC0),
    primary: Color(0xFF83AFFF),
    primarySoft: Color(0xFF202F49),
    text: Color(0xFFE7ECF4),
    textMuted: Color(0xFFA1AEC1),
    border: Color(0xFF303B4B),
    success: Color(0xFF61D6A5),
    warning: Color(0xFFFFC36A),
    critical: Color(0xFFFF818B),
    infoSurface: Color(0xFF1B2B43),
    infoBorder: Color(0xFF344C70),
    warningSurface: Color(0xFF342A1D),
    warningBorder: Color(0xFF645033),
  );

  static ThemeData get light => _build(_lightPalette, Brightness.light);
  static ThemeData get dark => _build(_darkPalette, Brightness.dark);

  static ThemeData _build(AppPalette palette, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: palette.primary,
      brightness: brightness,
      surface: palette.surface,
      error: palette.critical,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: palette.border),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      extensions: [palette],
      scaffoldBackgroundColor: palette.canvas,
      textTheme: AppTypography.textTheme(palette),
      dividerColor: palette.border,
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: shape,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surface,
        foregroundColor: palette.text,
        elevation: 0,
        centerTitle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
        titleTextStyle: AppTypography.textTheme(palette).titleLarge,
        contentTextStyle: AppTypography.textTheme(palette).bodyMedium,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        textStyle: AppTypography.textTheme(palette).bodyMedium,
        shape: shape,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        labelStyle: TextStyle(color: palette.textMuted),
        hintStyle: TextStyle(color: palette.textMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: palette.primary, width: 1.4),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: AppTypography.textTheme(palette).bodyMedium,
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(palette.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          side: WidgetStatePropertyAll(BorderSide(color: palette.border)),
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(palette.canvas),
        dataRowColor: WidgetStatePropertyAll(palette.surface),
        dividerThickness: 1,
        headingTextStyle: TextStyle(
          color: palette.textMuted,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        dataTextStyle: TextStyle(color: palette.text, fontSize: 13),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: palette.primarySoft,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(color: palette.text, fontSize: 11),
        ),
      ),
    );
  }
}
