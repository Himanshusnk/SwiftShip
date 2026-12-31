import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swiftship_control_center/app/app.dart';
import 'package:swiftship_control_center/features/overview/data/demo_operational_dataset.dart';
import 'package:swiftship_control_center/features/overview/providers/overview_providers.dart';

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

    expect(find.text('Exceptions'), findsWidgets);
    expect(find.text('Exception type'), findsOneWidget);
    expect(find.text('Financial impact'), findsOneWidget);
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

  testWidgets(
    'dashboard filters are available and exceptions open source records',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            overviewDashboardProvider.overrideWith(
              (ref) async => DemoOperationalDataset.summary,
            ),
          ],
          child: const SwiftShipApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Carrier'), findsOneWidget);
      expect(find.text('Customer tier'), findsOneWidget);
      expect(find.text('Exception type'), findsOneWidget);

      final firstOrder =
          DemoOperationalDataset.summary.criticalExceptions.first.orderId!;
      await tester.scrollUntilVisible(
        find.textContaining(firstOrder).first,
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.textContaining(firstOrder).first);
      await tester.pumpAndSettle();

      expect(find.text('ERP order'), findsOneWidget);
      expect(find.text('Carrier tracking'), findsOneWidget);
      expect(find.text('Invoice'), findsOneWidget);
    },
  );
}
