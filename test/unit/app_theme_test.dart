import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftship_control_center/core/theme/app_colors.dart';
import 'package:swiftship_control_center/core/theme/app_theme.dart';

void main() {
  test('light and dark themes provide distinct centralized palettes', () {
    final light = AppTheme.light;
    final dark = AppTheme.dark;
    final lightPalette = light.extension<AppPalette>()!;
    final darkPalette = dark.extension<AppPalette>()!;

    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(lightPalette.canvas, isNot(darkPalette.canvas));
    expect(lightPalette.sidebar, isNot(darkPalette.sidebar));
    expect(light.dataTableTheme.dataTextStyle?.color, lightPalette.text);
    expect(dark.dataTableTheme.dataTextStyle?.color, darkPalette.text);
    expect(light.dialogTheme.backgroundColor, lightPalette.surface);
    expect(dark.dialogTheme.backgroundColor, darkPalette.surface);
  });
}
