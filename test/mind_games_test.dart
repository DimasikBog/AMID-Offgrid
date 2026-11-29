import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:amid_offgrid/models/games/mind_games.dart';

void main() {
  test('pairs block a third flip, match pairs and finish', () {
    final g = MemoryPairs(Random(2));
    for (var value = 0; value < 8; value++) {
      final pair = [
        for (var i = 0; i < 16; i++)
          if (g.cards[i] == value) i,
      ];
      expect(g.flip(pair.first), isTrue);
      expect(g.flip(pair.first), isFalse);
      g.flip(pair.last);
    }
    expect(g.finished, isTrue);
    expect(g.moves, 8);
  });
  test(
    'mines first move and adjacent area are safe; flags and flood are bounded',
    () {
      for (var seed = 0; seed < 20; seed++) {
        final g = MineField(Random(seed));
        g.reveal(27);
        expect(g.mines, hasLength(10));
        expect(g.mines.intersection({27, ...g.around(27)}), isEmpty);
        expect(g.revealed.contains(27), isTrue);
        final mine = g.mines.first;
        g.flag(mine);
        g.reveal(mine);
        expect(g.lost, isFalse);
        g.flag(mine);
        g.reveal(mine);
        expect(g.lost, isTrue);
      }
    },
  );
  test('sudoku keeps clues immutable and completes only with solution', () {
    final g = SudokuPuzzle(Random(7));
    final fixed = g.fixed.indexOf(true), free = g.fixed.indexOf(false);
    expect(g.set(fixed, 0), isFalse);
    g.set(free, g.solution[free] % 9 + 1);
    expect(g.correct(free), isFalse);
    for (var i = 0; i < 81; i++) {
      if (!g.fixed[i]) g.set(i, g.solution[i]);
    }
    expect(g.solved, isTrue);
  });
  test('word guesses are unique and finish with all letters', () {
    final g = WordPuzzle(Random(1));
    g.guess('!');
    expect(g.guessed, isEmpty);
    for (final c in g.word.split('')) {
      g.guess(c);
      g.guess(c);
    }
    expect(g.won, isTrue);
    expect(g.mistakes, 0);
  });
  test('snake rejects reversal and stops at wall; food never inside body', () {
    final g = SnakeGame(Random(4));
    expect(g.body.contains(g.food), isFalse);
    g.steer(0);
    expect(g.pending, 2);
    for (var i = 0; i < 10; i++) {
      g.step();
    }
    expect(g.finished, isTrue);
  });
  test('sequence requires every step and cannot advance after failure', () {
    final g = SequenceGame(Random(2));
    g.nextRound();
    expect(g.press((g.sequence.first + 1) % 4), isFalse);
    expect(g.lost, isTrue);
    g.nextRound();
    expect(g.sequence, hasLength(1));
  });
}
