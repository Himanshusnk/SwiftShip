import 'package:material_ui/material_ui.dart';

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.surface,
    required this.sidebar,
    required this.sidebarSelected,
    required this.sidebarText,
    required this.sidebarMuted,
    required this.primary,
    required this.primarySoft,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.success,
    required this.warning,
    required this.critical,
    required this.infoSurface,
    required this.infoBorder,
    required this.warningSurface,
    required this.warningBorder,
  });

  final Color canvas;
  final Color surface;
  final Color sidebar;
  final Color sidebarSelected;
  final Color sidebarText;
  final Color sidebarMuted;
  final Color primary;
  final Color primarySoft;
  final Color text;
  final Color textMuted;
  final Color border;
  final Color success;
  final Color warning;
  final Color critical;
  final Color infoSurface;
  final Color infoBorder;
  final Color warningSurface;
  final Color warningBorder;

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>()!;

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? sidebar,
    Color? sidebarSelected,
    Color? sidebarText,
    Color? sidebarMuted,
    Color? primary,
    Color? primarySoft,
    Color? text,
    Color? textMuted,
    Color? border,
    Color? success,
    Color? warning,
    Color? critical,
    Color? infoSurface,
    Color? infoBorder,
    Color? warningSurface,
    Color? warningBorder,
  }) => AppPalette(
    canvas: canvas ?? this.canvas,
    surface: surface ?? this.surface,
    sidebar: sidebar ?? this.sidebar,
    sidebarSelected: sidebarSelected ?? this.sidebarSelected,
    sidebarText: sidebarText ?? this.sidebarText,
    sidebarMuted: sidebarMuted ?? this.sidebarMuted,
    primary: primary ?? this.primary,
    primarySoft: primarySoft ?? this.primarySoft,
    text: text ?? this.text,
    textMuted: textMuted ?? this.textMuted,
    border: border ?? this.border,
    success: success ?? this.success,
    warning: warning ?? this.warning,
    critical: critical ?? this.critical,
    infoSurface: infoSurface ?? this.infoSurface,
    infoBorder: infoBorder ?? this.infoBorder,
    warningSurface: warningSurface ?? this.warningSurface,
    warningBorder: warningBorder ?? this.warningBorder,
  );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      sidebarSelected: Color.lerp(sidebarSelected, other.sidebarSelected, t)!,
      sidebarText: Color.lerp(sidebarText, other.sidebarText, t)!,
      sidebarMuted: Color.lerp(sidebarMuted, other.sidebarMuted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      critical: Color.lerp(critical, other.critical, t)!,
      infoSurface: Color.lerp(infoSurface, other.infoSurface, t)!,
      infoBorder: Color.lerp(infoBorder, other.infoBorder, t)!,
      warningSurface: Color.lerp(warningSurface, other.warningSurface, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
    );
  }
}
