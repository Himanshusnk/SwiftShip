import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme_controller.dart';
import '../../../../core/theme/app_colors.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedMode = ref.watch(themeModeProvider);
    final palette = AppPalette.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Appearance',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 5),
              Text(
                'Choose how SwiftShip looks on this device.',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: palette.textMuted),
              ),
              const SizedBox(height: 20),
              Card(
                child: Column(
                  children: [
                    _ThemeOption(
                      mode: ThemeMode.system,
                      selectedMode: selectedMode,
                      icon: Icons.brightness_auto_outlined,
                      title: 'System default',
                      description:
                          'Follow the appearance setting on this device.',
                      onSelect: () => ref
                          .read(themeModeProvider.notifier)
                          .select(ThemeMode.system),
                    ),
                    Divider(height: 1, color: palette.border),
                    _ThemeOption(
                      mode: ThemeMode.light,
                      selectedMode: selectedMode,
                      icon: Icons.light_mode_outlined,
                      title: 'Light',
                      description: 'Use the light workspace palette.',
                      onSelect: () => ref
                          .read(themeModeProvider.notifier)
                          .select(ThemeMode.light),
                    ),
                    Divider(height: 1, color: palette.border),
                    _ThemeOption(
                      mode: ThemeMode.dark,
                      selectedMode: selectedMode,
                      icon: Icons.dark_mode_outlined,
                      title: 'Dark',
                      description: 'Use the dark workspace palette.',
                      onSelect: () => ref
                          .read(themeModeProvider.notifier)
                          .select(ThemeMode.dark),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Icon(Icons.palette_outlined, color: palette.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Your selection is saved in this browser and applied to charts, tables, menus, dialogs, and navigation.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.mode,
    required this.selectedMode,
    required this.icon,
    required this.title,
    required this.description,
    required this.onSelect,
  });

  final ThemeMode mode;
  final ThemeMode selectedMode;
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final selected = mode == selectedMode;
    return ListTile(
      leading: Icon(
        icon,
        color: selected ? palette.primary : palette.textMuted,
      ),
      title: Text(title),
      subtitle: Text(description),
      trailing: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: selected ? palette.primary : palette.textMuted,
      ),
      selected: selected,
      onTap: onSelect,
    );
  }
}
