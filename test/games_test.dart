import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:amid_offgrid/models/games/board_games.dart';

void main() {
  test('noughts reject occupied and finished moves; draws terminate', () {
    final g = Noughts();
    for (final i in [0, 3, 1, 4, 2]) {
      expect(g.play(i), isTrue);
    }
    expect(g.winner, 'X');
    expect(g.play(8), isFalse);
    final draw = Noughts();
    for (final i in [0, 1, 2, 4, 3, 5, 7, 6, 8]) {
      draw.play(i);
    }
    expect(draw.finished, isTrue);
    expect(draw.winner, isEmpty);
  });
  test('2048 merges only once per move and preserves tile sum', () {
    expect(MergePuzzle.merge([2, 2, 2, 2]), [4, 4, 0, 0]);
    expect(MergePuzzle.merge([4, 4, 8, 0]), [8, 8, 0, 0]);
    final g = MergePuzzle(Random(1));
    g.cells.setAll(0, [2, 2, 0, 0, ...List.filled(12, 0)]);
    expect(g.move(0), isTrue);
    expect(g.score, 4);
    expect(g.cells[0], 4);
    expect(g.cells.reduce((a, b) => a + b), anyOf(6, 8));
  });
  test('sliding puzzle shuffles only legal moves and keeps one blank', () {
    final g = SlidePuzzle(Random(5));
    expect(g.cells.toSet(), hasLength(16));
    expect(g.solved, isFalse);
    final index = g.neighbors.first;
    final value = g.cells[index];
    final blank = g.empty;
    expect(g.move(index), isTrue);
    expect(g.cells[blank], value);
    expect(g.empty, index);
    expect(g.move(index), isFalse);
  });
  test('lights toggles are reversible and starting puzzle is not solved', () {
    final g = LightsPuzzle(Random(3));
    final before = List<bool>.from(g.cells);
    expect(g.solved, isFalse);
    g.toggle(0);
    g.toggle(0);
    expect(g.cells, before);
  });
}
