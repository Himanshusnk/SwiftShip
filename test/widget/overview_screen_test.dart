import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swiftship_control_center/app/app.dart';

void main() {
  testWidgets('overview shell renders its module and KPI structure', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: SwiftShipApp()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Operational overview'), findsOneWidget);
    expect(find.text('Setup needed'), findsOneWidget);
    expect(find.text('Total financial exposure'), findsOneWidget);
  });

  testWidgets('desktop sidebar navigates to the selected module', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: SwiftShipApp()));
    await tester.pump();
    await tester.tap(find.text('Exceptions').first);
    await tester.pump();

    expect(find.text('authorized exception queue query'), findsOneWidget);
  });

  testWidgets('top navigation theme menu applies dark mode', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SwiftShipApp()));
    await tester.pump();
    final themeMenu = tester.widget<PopupMenuButton<ThemeMode>>(
      find.byType(PopupMenuButton<ThemeMode>),
    );
    themeMenu.onSelected!(ThemeMode.dark);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final pageContext = tester.element(find.text('Operational overview'));
    expect(Theme.of(pageContext).brightness, Brightness.dark);
  });
}
