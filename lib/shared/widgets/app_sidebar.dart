import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../features/auth/providers/auth_providers.dart';

class AppSidebar extends ConsumerWidget {
  const AppSidebar({required this.location, super.key});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAuthenticated = ref.watch(isAuthenticatedProvider);
    final palette = AppPalette.of(context);

    return Container(
      width: 248,
      color: palette.sidebar,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 18, 28),
              child: Row(
                children: [
                  Icon(
                    Icons.local_shipping_outlined,
                    color: palette.sidebarText,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'SwiftShip\nControl Center',
                      style: TextStyle(
                        color: palette.sidebarText,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (final module in AppModule.values.where(
              (module) => module != AppModule.settings,
            ))
              _SidebarItem(
                module: module,
                selected: location == module.path,
                locked: module.requiresAuth && !isAuthenticated,
                onTap: () => context.go(module.path),
              ),
            const Spacer(),
            _SidebarItem(
              module: AppModule.settings,
              selected: location == AppModule.settings.path,
              locked: false,
              onTap: () => context.go(AppModule.settings.path),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'OPERATIONS WORKSPACE',
                style: TextStyle(
                  color: palette.sidebarMuted,
                  fontSize: 10,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.module,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  final AppModule module;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          dense: true,
          selected: selected,
          selectedTileColor: palette.sidebarSelected,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          leading: Icon(module.icon, size: 19),
          title: Text(module.label, style: const TextStyle(fontSize: 13)),
          trailing: locked
              ? Icon(Icons.lock_outline, size: 14, color: palette.sidebarMuted)
              : null,
          textColor: palette.sidebarMuted,
          iconColor: palette.sidebarMuted,
          selectedColor: palette.sidebarText,
          onTap: onTap,
        ),
      ),
    );
  }
}
