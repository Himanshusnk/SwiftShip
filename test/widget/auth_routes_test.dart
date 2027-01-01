import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:swiftship_control_center/app/app.dart';
import 'package:swiftship_control_center/features/overview/data/demo_operational_dataset.dart';
import 'package:swiftship_control_center/features/overview/providers/overview_providers.dart';

void main() {
  testWidgets('protected routes redirect unauthenticated users to login', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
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

    await tester.tap(find.text('Data Ingestion').first);
    await tester.pumpAndSettle();

    expect(find.text('Operator sign in'), findsOneWidget);
    expect(find.textContaining('/ingestion'), findsWidgets);
  });

  testWidgets('public diagnosis route opens without login', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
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

    await tester.tap(find.text('Diagnosis').first);
    await tester.pumpAndSettle();

    expect(find.text('Diagnosis & customer emails'), findsOneWidget);
    expect(find.textContaining('Grounding check passed'), findsOneWidget);
    expect(find.text('Carrier dispute notice'), findsOneWidget);
    expect(find.text('Customer update'), findsOneWidget);
  });
}
