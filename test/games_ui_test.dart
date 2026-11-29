import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:amid_offgrid/screens/games/board_game_screen.dart';
import 'package:amid_offgrid/screens/games/mind_game_screen.dart';
import 'package:amid_offgrid/screens/games/timed_game_screen.dart';

void main() {
  for (final width in [320.0, 1000.0]) {
    for (final id in [
      'noughts',
      'slide',
      'lights',
      'merge',
      'memory',
      'mines',
      'sudoku',
      'word',
      'snake',
      'sequence',
    ]) {
      testWidgets('$id at width $width is playable without overflow', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final screen = ['noughts', 'slide', 'lights', 'merge'].contains(id)
            ? BoardGameScreen(id: id)
            : ['snake', 'sequence'].contains(id)
            ? TimedGameScreen(snake: id == 'snake')
            : MindGameScreen(id: id);
        await tester.pumpWidget(
          MaterialApp(
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: screen,
          ),
        );
        await tester.pumpAndSettle();
        if (id == 'noughts') {
          expect(
            tester.getTopLeft(find.byKey(const ValueKey('game-cell-3'))).dy,
            greaterThan(
              tester.getTopLeft(find.byKey(const ValueKey('game-cell-2'))).dy,
            ),
          );
          await tester.tap(find.byKey(const ValueKey('game-cell-0')));
          await tester.pump();
          expect(find.text('Хід: O'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
