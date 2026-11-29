import 'package:flutter/material.dart';

import '../models/appearance.dart';
import '../services/store.dart';
import '../widgets/appearance_preview.dart';
import '../widgets/appearance_style_card.dart';
import '../widgets/common.dart';

class AppearanceScreen extends StatefulWidget {
  const AppearanceScreen({super.key, required this.store});
  final AppStore store;

  @override
  State<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends State<AppearanceScreen> {
  final _scroll = ScrollController();
  AppearanceCollection? _collection;
  bool _saving = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _save(Future<dynamic> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await guarded(context, action);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Твій стиль'),
      actions: [
        IconButton(
          tooltip: 'Показати попередній вигляд',
          onPressed: () {
            if (!_scroll.hasClients) return;
            if (MediaQuery.disableAnimationsOf(context)) {
              _scroll.jumpTo(0);
              return;
            }
            _scroll.animateTo(
              0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            );
          },
          icon: const Icon(Icons.vertical_align_top_rounded),
        ),
        const SizedBox(width: 8),
      ],
    ),
    body: ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final brightness = switch (store.themePreference) {
          'light' => Brightness.light,
          'dark' => Brightness.dark,
          _ => MediaQuery.platformBrightnessOf(context),
        };
        final selected = appearancePreset(store.themeStyle);
        final presets = appearancePresets.where(
          (preset) => _collection == null || preset.collection == _collection,
        );
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Text(
                  'Простір у твоєму стилі',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  '${appearancePresets.length} тем. Від тихої природи до неону — усі доступні без мережі.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 20),
                AppearancePreview(preset: selected, brightness: brightness),
                const Section('Світло'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in {
                      'system': (
                        'Як на пристрої',
                        Icons.brightness_auto_outlined,
                      ),
                      'light': ('Світлий', Icons.light_mode_outlined),
                      'dark': ('Темний', Icons.dark_mode_outlined),
                    }.entries)
                      ChoiceChip(
                        key: ValueKey('appearance-mode-${entry.key}'),
                        avatar: Icon(entry.value.$2, size: 18),
                        label: Text(entry.value.$1),
                        selected: store.themePreference == entry.key,
                        onSelected: _saving
                            ? null
                            : (_) => _save(
                                () => store.setThemePreference(entry.key),
                              ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _saving
                        ? 'Зберігаємо оформлення…'
                        : 'Вибрано: ${selected.name}. Збережено на пристрої.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const Section('Колекція стилів'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      key: const ValueKey('appearance-filter-all'),
                      label: Text('Усі · ${appearancePresets.length}'),
                      selected: _collection == null,
                      onSelected: (_) => setState(() => _collection = null),
                    ),
                    for (final collection in AppearanceCollection.values)
                      ChoiceChip(
                        key: ValueKey('appearance-filter-${collection.name}'),
                        label: Text(collection.label),
                        selected: _collection == collection,
                        onSelected: (_) =>
                            setState(() => _collection = collection),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, box) {
                    final largeText =
                        MediaQuery.textScalerOf(context).scale(16) > 24;
                    final columns = largeText
                        ? 1
                        : box.maxWidth >= 840
                        ? 3
                        : box.maxWidth >= 540
                        ? 2
                        : 1;
                    final width = (box.maxWidth - (columns - 1) * 12) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final preset in presets)
                          SizedBox(
                            width: width,
                            child: AppearanceStyleCard(
                              preset: preset,
                              brightness: brightness,
                              selected: store.themeStyle == preset.id,
                              onTap: _saving
                                  ? null
                                  : () => _save(
                                      () => store.setThemeStyle(preset.id),
                                    ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
                const Text(
                  'Оформлення зберігається без мережі та в активному офлайн-профілі. Карти, моделі й дозволи залишаються твоїми. Масштаб тексту читача налаштовується у матеріалах.',
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
