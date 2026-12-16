import 'package:amid_offgrid/screens/survival_screen.dart';
import 'package:amid_offgrid/services/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  testWidgets('bundled guide opens a lesson with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fixture = (await tester.runAsync(openTestStore))!;
    final services = Services(fixture.store);
    try {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: SurvivalScreen(services: services),
        ),
      );
      await tester.pumpAndSettle();
      final water = find.text('Як зробити воду безпечнішою');
      await tester.scrollUntilVisible(water, 160);
      await tester.tap(water);
      await tester.pumpAndSettle();
      expect(find.text('02. Як зробити воду безпечнішою'), findsOneWidget);
      expect(find.text('Довідник'), findsOneWidget);
      expect(find.text('Запитати про статтю'), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      services.dispose();
      await tester.runAsync(() async {
        await fixture.store.close();
        await fixture.root.delete(recursive: true);
      });
    }
  });
}
