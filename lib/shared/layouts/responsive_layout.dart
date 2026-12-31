import 'package:material_ui/material_ui.dart';
import '../../app/router.dart';
import '../../config/app_constants.dart';
import '../widgets/app_header.dart';
import '../widgets/app_sidebar.dart';

class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({
    required this.location,
    required this.child,
    super.key,
  });

  final String location;
  final Widget child;

  int get _selectedIndex {
    final index = AppModule.values.indexWhere(
      (module) => module.path == location,
    );
    return index < 0 ? 0 : index;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact =
          constraints.maxWidth < AppConstants.compactNavigationBreakpoint;
      final selectedModule = AppModule.values[_selectedIndex];
      if (!compact) {
        return Scaffold(
          body: Row(
            children: [
              AppSidebar(location: location),
              Expanded(
                child: Column(
                  children: [
                    AppHeader(module: selectedModule),
                    Expanded(child: child),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      final scaffoldKey = GlobalKey<ScaffoldState>();
      return Scaffold(
        key: scaffoldKey,
        drawer: Drawer(width: 280, child: AppSidebar(location: location)),
        body: Column(
          children: [
            AppHeader(
              module: selectedModule,
              onMenu: () => scaffoldKey.currentState?.openDrawer(),
            ),
            Expanded(child: child),
          ],
        ),
      );
    },
  );
}
