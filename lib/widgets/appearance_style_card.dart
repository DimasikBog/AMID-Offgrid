import 'package:flutter/material.dart';

import '../models/appearance.dart';
import 'app_theme.dart';

class AppearanceStyleCard extends StatelessWidget {
  const AppearanceStyleCard({
    super.key,
    required this.preset,
    required this.brightness,
    required this.selected,
    required this.onTap,
  });

  final AppearancePreset preset;
  final Brightness brightness;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final preview = offgridTheme(brightness, style: preset.id).colorScheme;
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(preset.radius),
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('appearance-${preset.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: preview.surface,
                      borderRadius: BorderRadius.circular(preset.radius),
                      border: Border.all(color: preview.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.explore_outlined,
                          color: preview.primary,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FractionallySizedBox(
                                widthFactor: .8,
                                child: Container(
                                  height: 6,
                                  color: preview.primary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              FractionallySizedBox(
                                widthFactor: .55,
                                child: Container(
                                  height: 5,
                                  color: preview.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: preview.primaryContainer,
                            borderRadius: BorderRadius.circular(preset.radius),
                            border: Border.all(color: preview.primary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        preset.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.check_circle, color: colors.primary, size: 22),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  preset.description,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (selected) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Активна тема',
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: colors.primary),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
