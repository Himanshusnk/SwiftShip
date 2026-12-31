import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_providers.dart';
import '../../app/router.dart';
import '../../app/theme_controller.dart';
import '../../core/theme/app_colors.dart';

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
    final themeMode = ref.watch(themeModeProvider);

    return Container(
      height: preferredSize.height,
      padding: EdgeInsets.symmetric(horizontal: onMenu == null ? 24 : 12),
      decoration: BoxDecoration(
        color: AppPalette.of(context).surface,
        border: Border(
          bottom: BorderSide(color: AppPalette.of(context).border),
        ),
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
            compact: onMenu != null,
          ),
          const SizedBox(width: 12),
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
          if (onMenu == null)
            CircleAvatar(
              radius: 17,
              backgroundColor: AppPalette.of(context).primarySoft,
              child: Icon(
                Icons.person_outline,
                size: 19,
                color: AppPalette.of(context).primary,
              ),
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
    required this.compact,
  });

  final bool configured;
  final bool startupFailed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = !configured
        ? AppPalette.of(context).textMuted
        : startupFailed
        ? AppPalette.of(context).critical
        : AppPalette.of(context).warning;
    final label = !configured
        ? (compact ? 'Setup needed' : 'Backend not configured')
        : startupFailed
        ? 'Startup failed'
        : (compact ? 'Backend ready' : 'Backend configured');

    return Tooltip(
      message: configured
          ? startupFailed
                ? 'Supabase could not initialize for this build.'
                : 'Supabase is initialized with the public client key. Dashboard data is served by the PostgreSQL reporting function.'
          : 'Provide the Supabase URL and public key at build time.',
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
