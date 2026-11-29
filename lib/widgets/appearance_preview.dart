import 'package:flutter/material.dart';

import '../models/appearance.dart';
import 'app_theme.dart';

/// A presentation sample, never a second navigation or a map/data claim.
class AppearancePreview extends StatelessWidget {
  const AppearancePreview({
    super.key,
    required this.preset,
    required this.brightness,
  });

  final AppearancePreset preset;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final theme = offgridTheme(brightness, style: preset.id);
    final colors = theme.colorScheme;
    return Semantics(
      label:
          'Попередній вигляд: ${preset.name}, ${brightness == Brightness.dark ? 'темний' : 'світлий'} режим',
      child: ExcludeSemantics(
        child: Theme(
          data: theme,
          child: DefaultTextStyle(
            style: theme.textTheme.bodyMedium!,
            child: Container(
              key: const ValueKey('appearance-live-preview'),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(preset.radius),
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(Icons.explore_outlined, color: colors.primary),
                      Text('AMID OFFGRID', style: theme.textTheme.labelLarge),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(preset.radius),
                        ),
                        child: Text(
                          'Попередній вигляд',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    preset.name,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(preset.description),
                  const SizedBox(height: 20),
                  LayoutBuilder(
                    builder: (context, box) {
                      final twoColumns =
                          box.maxWidth >= 460 &&
                          MediaQuery.textScalerOf(context).scale(16) <= 24;
                      final width = twoColumns
                          ? (box.maxWidth - 12) / 2
                          : box.maxWidth;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final item in [
                            (Icons.map_outlined, 'Мої місця', 'Карти та точки'),
                            (
                              Icons.menu_book_outlined,
                              'Моя бібліотека',
                              'Матеріали й нотатки',
                            ),
                          ])
                            SizedBox(
                              width: width,
                              child: Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      Icon(item.$1, color: colors.primary),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.$2,
                                              style: theme.textTheme.titleSmall,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              item.$3,
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
