import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

enum StatusTone { healthy, warning, critical, neutral }

class StatusBadge extends StatelessWidget {
  const StatusBadge({required this.label, required this.tone, super.key});

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      StatusTone.healthy => AppPalette.of(context).success,
      StatusTone.warning => AppPalette.of(context).warning,
      StatusTone.critical => AppPalette.of(context).critical,
      StatusTone.neutral => AppPalette.of(context).textMuted,
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
