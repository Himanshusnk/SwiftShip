import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_providers.dart';
import '../../app/router.dart';
import '../../app/theme_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../features/auth/providers/auth_providers.dart';
import '../../features/overview/providers/overview_providers.dart';

class AppHeader extends ConsumerWidget implements PreferredSizeWidget {
  const AppHeader({required this.module, this.onMenu, super.key});

  final AppModule module;
  final VoidCallback? onMenu;

  @override
  Size get preferredSize => const Size.fromHeight(76);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configured = ref.watch(appConfigurationProvider).isSupabaseConfigured;
    final startupError = ref.watch(supabaseStartupErrorProvider);
    final overviewState = ref.watch(overviewDashboardProvider);
    final themeMode = ref.watch(themeModeProvider);
    final user = ref.watch(currentUserProvider);
    final palette = AppPalette.of(context);

    final isLiveData =
        configured &&
        startupError == null &&
        overviewState.asData?.value.isDemoData == false;
    final hasDataError = overviewState.hasError;

    return Container(
      height: preferredSize.height,
      padding: EdgeInsets.symmetric(horizontal: onMenu == null ? 24 : 12),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          if (onMenu != null) ...[
            IconButton(
              tooltip: 'Open navigation',
              onPressed: onMenu,
              icon: const Icon(Icons.menu),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  module.label,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  module.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _ConnectionPill(
            configured: configured,
            startupFailed: startupError != null,
            isLiveData: isLiveData,
            hasDataError: hasDataError,
            compact: onMenu != null,
          ),
          const SizedBox(width: 8),
          PopupMenuButton<ThemeMode>(
            tooltip: 'Theme: ${_themeLabel(themeMode)}',
            initialValue: themeMode,
            onSelected: (mode) =>
                unawaited(ref.read(themeModeProvider.notifier).select(mode)),
            itemBuilder: (context) => [
              for (final mode in ThemeMode.values)
                PopupMenuItem(
                  value: mode,
                  child: Row(
                    children: [
                      Icon(_themeIcon(mode), size: 18),
                      const SizedBox(width: 10),
                      Text(_themeLabel(mode)),
                      if (mode == themeMode) ...[
                        const Spacer(),
                        const Icon(Icons.check, size: 17),
                      ],
                    ],
                  ),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Icon(_themeIcon(themeMode), size: 20),
            ),
          ),
          if (user != null)
            PopupMenuButton<String>(
              tooltip: 'Account: ${user.email ?? 'Signed in'}',
              onSelected: (action) {
                if (action == 'sign_out') {
                  unawaited(ref.read(authRepositoryProvider).signOut());
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  enabled: false,
                  child: Text(
                    user.email ?? 'Operator',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'sign_out',
                  child: Row(
                    children: [
                      Icon(Icons.logout, size: 18),
                      SizedBox(width: 10),
                      Text('Sign out'),
                    ],
                  ),
                ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: CircleAvatar(
                  radius: 17,
                  backgroundColor: palette.primarySoft,
                  child: Icon(
                    Icons.verified_user_outlined,
                    size: 18,
                    color: palette.primary,
                  ),
                ),
              ),
            )
          else if (onMenu == null)
            TextButton.icon(
              onPressed: () => context.go(AppModule.loginPath),
              icon: const Icon(Icons.login, size: 17),
              label: const Text('Sign in'),
            )
          else
            IconButton(
              tooltip: 'Sign in',
              onPressed: () => context.go(AppModule.loginPath),
              icon: const Icon(Icons.login, size: 20),
            ),
        ],
      ),
    );
  }
}

String _themeLabel(ThemeMode mode) => switch (mode) {
  ThemeMode.system => 'System default',
  ThemeMode.light => 'Light theme',
  ThemeMode.dark => 'Dark theme',
};

IconData _themeIcon(ThemeMode mode) => switch (mode) {
  ThemeMode.system => Icons.brightness_auto_outlined,
  ThemeMode.light => Icons.light_mode_outlined,
  ThemeMode.dark => Icons.dark_mode_outlined,
};

class _ConnectionPill extends StatelessWidget {
  const _ConnectionPill({
    required this.configured,
    required this.startupFailed,
    required this.isLiveData,
    required this.hasDataError,
    required this.compact,
  });

  final bool configured;
  final bool startupFailed;
  final bool isLiveData;
  final bool hasDataError;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final Color color;
    final String label;
    final String tooltip;

    if (!configured) {
      color = palette.textMuted;
      label = compact ? 'Setup needed' : 'Demo mode';
      tooltip =
          'Provide SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY at build time for live Supabase data.';
    } else if (startupFailed) {
      color = palette.critical;
      label = 'Startup failed';
      tooltip = 'Supabase could not initialize for this build.';
    } else if (isLiveData) {
      color = palette.success;
      label = compact ? 'Live' : 'Supabase live';
      tooltip =
          'Connected to Supabase. Dashboard metrics are calculated and returned by PostgreSQL.';
    } else if (hasDataError) {
      color = palette.critical;
      label = compact ? 'Error' : 'Database error';
      tooltip =
          'Supabase initialized, but the reporting RPC returned an error.';
    } else {
      color = palette.warning;
      label = compact ? 'Connecting' : 'Connecting…';
      tooltip =
          'Supabase is initialized with the public publishable key. Waiting for reporting response.';
    }

    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 7, color: color),
            const SizedBox(width: 7),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
