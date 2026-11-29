import 'package:amid_offgrid/models/appearance.dart';
import 'package:amid_offgrid/screens/appearance_screen.dart';
import 'package:amid_offgrid/widgets/app_theme.dart';
import 'package:amid_offgrid/widgets/appearance_preview.dart';
import 'package:amid_offgrid/widgets/appearance_style_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('palettes preserve existing IDs and preference roundtrips reject unknown values atomically', () async {
    expect(appearancePresets, hasLength(18));
    expect(appearancePresets.map((p) => p.id).toSet(), hasLength(18));
    expect(
      appearancePresets.map((p) => p.id),
      containsAll([
        'forest',
        'cyberpunk',
        'classic',
        'ocean',
        'midnight',
        'sand',
        'rose',
        'mono',
        'ember',
        'lavender',
      ]),
    );
    expect(
      appearancePresets
          .map(
            (p) =>
                offgridTheme(Brightness.dark, style: p.id).colorScheme.primary,
          )
          .toSet(),
      hasLength(18),
    );
    final a = await openTestStore(), b = await openTestStore();
    try {
      await a.store.setThemeStyle('cyberpunk');
      await b.store.restore(a.store.backup());
      expect(b.store.themeStyle, 'cyberpunk');
      final before = b.store.snapshot();
      await expectLater(
        b.store.restore({...a.store.backup(), 'themeStyle': 'script'}),
        throwsFormatException,
      );
      expect(b.store.snapshot(), before);
      await a.store.setThemeStyle('classic');
      await b.store.applyPersonalization(a.store.personalization);
      expect(b.store.themeStyle, 'classic');
      for (final preset in appearancePresets.skip(10)) {
        await a.store.setThemeStyle(preset.id);
        await a.store.setThemePreference('dark');
        await b.store.restore(a.store.backup());
        expect(b.store.themeStyle, preset.id);
        await a.store.setThemePreference('light');
        await b.store.applyPersonalization(a.store.personalization);
        expect(b.store.themeStyle, preset.id);
        expect(b.store.themePreference, 'light');
      }
    } finally {
      await a.store.close();
      await b.store.close();
      await a.root.delete(recursive: true);
      await b.root.delete(recursive: true);
    }
  });
  for (final preset in appearancePresets) {
    for (final brightness in Brightness.values) {
      test('${preset.id} $brightness has readable text and controls', () {
        final colors = offgridTheme(brightness, style: preset.id).colorScheme;
        for (final pair in [
          (colors.onSurface, colors.surface),
          (colors.onSurface, colors.surfaceContainerLow),
          (colors.onSurfaceVariant, colors.surface),
          (colors.onSurfaceVariant, colors.surfaceContainerLow),
          (colors.primary, colors.surface),
          (colors.primary, colors.surfaceContainerLow),
          (colors.onPrimary, colors.primary),
          (colors.onPrimaryContainer, colors.primaryContainer),
          (colors.onSecondary, colors.secondary),
        ]) {
          final a = pair.$1.computeLuminance();
          final b = pair.$2.computeLuminance();
          final ratio = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason: '${preset.id} $brightness: ${pair.$1} on ${pair.$2}',
          );
        }
      });
    }
  }
  for (final width in [320.0, 768.0, 1024.0, 1440.0]) {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'styles remain usable at width $width $brightness scale $scale',
          (tester) async {
            tester.view.physicalSize = Size(width, 900);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final f = (await tester.runAsync(openTestStore))!;
            try {
              await tester.runAsync(
                () => f.store.setThemePreference(brightness.name),
              );
              await tester.pumpWidget(
                MaterialApp(
                  theme: offgridTheme(brightness, style: 'cyberpunk'),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: AppearanceScreen(store: f.store),
                ),
              );
              await tester.pumpAndSettle();
              await tester.scrollUntilVisible(
                find.byKey(const ValueKey('appearance-cyberpunk')),
                250,
              );
              await tester.pumpAndSettle();
              await tester.tap(
                find.byKey(const ValueKey('appearance-cyberpunk')),
              );
              await tester.runAsync(() async {
                await Future<void>.delayed(const Duration(milliseconds: 100));
              });
              await tester.pumpAndSettle();
              expect(f.store.themeStyle, 'cyberpunk');
              await tester.scrollUntilVisible(
                find.byKey(const ValueKey('appearance-cherry')),
                400,
              );
              expect(tester.takeException(), isNull);
            } finally {
              await tester.pumpWidget(const SizedBox.shrink());
              await tester.runAsync(() async {
                await f.store.close();
                await f.root.delete(recursive: true);
              });
            }
          },
        );
      }
    }
  }
  testWidgets(
    'collection filters preserve selection and preview follows saved mode',
    (tester) async {
      final f = (await tester.runAsync(openTestStore))!;
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: offgridTheme(Brightness.light),
            home: AppearanceScreen(store: f.store),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('appearance-filter-minimal')),
          250,
        );
        await tester.tap(
          find.byKey(const ValueKey('appearance-filter-minimal')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('appearance-cherry')), findsNothing);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('appearance-terminal')),
          250,
        );
        await tester.tap(find.byKey(const ValueKey('appearance-terminal')));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pumpAndSettle();
        expect(f.store.themeStyle, 'terminal');
        await tester.tap(find.byTooltip('Показати попередній вигляд'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<AppearancePreview>(find.byType(AppearancePreview))
              .preset
              .id,
          'terminal',
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('appearance-mode-dark')),
          -400,
        );
        await tester.tap(find.byKey(const ValueKey('appearance-mode-dark')));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pumpAndSettle();
        expect(f.store.themePreference, 'dark');
        await tester.tap(find.byTooltip('Показати попередній вигляд'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<AppearancePreview>(find.byType(AppearancePreview))
              .brightness,
          Brightness.dark,
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('appearance-filter-all')),
          250,
        );
        await tester.tap(find.byKey(const ValueKey('appearance-filter-all')));
        await tester.pumpAndSettle();
        expect(f.store.themeStyle, 'terminal');
        expect(find.byKey(const ValueKey('appearance-cherry')), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await f.store.close();
          await f.root.delete(recursive: true);
        });
      }
    },
  );
  testWidgets('theme cards can be selected with the keyboard', (tester) async {
    var selections = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: offgridTheme(Brightness.dark),
        home: Scaffold(
          body: AppearanceStyleCard(
            preset: appearancePreset('terminal'),
            brightness: Brightness.dark,
            selected: false,
            onTap: () => selections++,
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selections, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'system mode follows device brightness without rewriting preference',
    (tester) async {
      final f = (await tester.runAsync(openTestStore))!;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      try {
        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        await tester.pumpWidget(
          MaterialApp(home: AppearanceScreen(store: f.store)),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<AppearancePreview>(find.byType(AppearancePreview))
              .brightness,
          Brightness.light,
        );
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<AppearancePreview>(find.byType(AppearancePreview))
              .brightness,
          Brightness.dark,
        );
        expect(f.store.themePreference, 'system');
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await f.store.close();
          await f.root.delete(recursive: true);
        });
      }
    },
  );
  testWidgets('return to preview works when animations are disabled', (
    tester,
  ) async {
    final f = (await tester.runAsync(openTestStore))!;
    try {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: AppearanceScreen(store: f.store),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('appearance-cherry')),
        500,
      );
      await tester.tap(find.byTooltip('Показати попередній вигляд'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('appearance-live-preview')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await f.store.close();
        await f.root.delete(recursive: true);
      });
    }
  });
}
