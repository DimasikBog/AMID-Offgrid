import 'dart:math';

class Noughts {
  final cells = List.filled(9, '');
  String turn = 'X';
  String get winner {
    for (final line in const [
      [0, 1, 2],
      [3, 4, 5],
      [6, 7, 8],
      [0, 3, 6],
      [1, 4, 7],
      [2, 5, 8],
      [0, 4, 8],
      [2, 4, 6],
    ]) {
      if (cells[line[0]].isNotEmpty &&
          line.every((i) => cells[i] == cells[line[0]])) {
        return cells[line[0]];
      }
    }
    return '';
  }

  bool get finished => winner.isNotEmpty || !cells.contains('');
  bool play(int i) {
    if (i < 0 || i >= 9 || finished || cells[i].isNotEmpty) return false;
    cells[i] = turn;
    turn = turn == 'X' ? 'O' : 'X';
    return true;
  }
}

class SlidePuzzle {
  SlidePuzzle([Random? random]) {
    final rng = random ?? Random();
    var previous = -1;
    for (var i = 0; i < 200; i++) {
      final choices = neighbors.where((i) => i != previous).toList();
      final old = empty;
      move(choices[rng.nextInt(choices.length)]);
      previous = old;
    }
    moves = 0;
  }
  final cells = List.generate(16, (i) => (i + 1) % 16);
  int moves = 0;
  int get empty => cells.indexOf(0);
  List<int> get neighbors => [
    for (var i = 0; i < 16; i++)
      if ((i ~/ 4 - empty ~/ 4).abs() + (i % 4 - empty % 4).abs() == 1) i,
  ];
  bool get solved => List.generate(
    16,
    (i) => (i + 1) % 16,
  ).indexed.every((e) => cells[e.$1] == e.$2);
  bool move(int i) {
    if (!neighbors.contains(i)) return false;
    cells[empty] = cells[i];
    cells[i] = 0;
    moves++;
    return true;
  }
}

class LightsPuzzle {
  LightsPuzzle([Random? random]) {
    final rng = random ?? Random();
    for (var i = 0; i < 20; i++) {
      toggle(rng.nextInt(25));
    }
    if (solved) toggle(12);
    moves = 0;
  }
  final cells = List.filled(25, false);
  int moves = 0;
  bool get solved => cells.every((c) => !c);
  void toggle(int i) {
    if (i < 0 || i >= 25) return;
    for (var j = 0; j < 25; j++) {
      if ((i ~/ 5 - j ~/ 5).abs() + (i % 5 - j % 5).abs() <= 1) {
        cells[j] = !cells[j];
      }
    }
    moves++;
  }
}

class MergePuzzle {
  MergePuzzle([Random? random]) : random = random ?? Random() {
    spawn();
    spawn();
  }
  final Random random;
  final cells = List.filled(16, 0);
  int score = 0;
  static List<int> merge(List<int> values) {
    final input = values.where((n) => n != 0).toList(), result = <int>[];
    for (var i = 0; i < input.length; i++) {
      if (i + 1 < input.length && input[i] == input[i + 1]) {
        result.add(input[i] * 2);
        i++;
      } else {
        result.add(input[i]);
      }
    }
    return [...result, ...List.filled(4 - result.length, 0)];
  }

  void spawn() {
    final free = [
      for (var i = 0; i < 16; i++)
        if (cells[i] == 0) i,
    ];
    if (free.isNotEmpty) {
      cells[free[random.nextInt(free.length)]] = random.nextInt(10) == 0
          ? 4
          : 2;
    }
  }

  bool move(int direction) {
    if (direction < 0 || direction > 3) return false;
    final before = List<int>.from(cells);
    for (var line = 0; line < 4; line++) {
      final indices = [
        for (var k = 0; k < 4; k++)
          switch (direction) {
            0 => line * 4 + k,
            1 => k * 4 + line,
            2 => line * 4 + 3 - k,
            _ => (3 - k) * 4 + line,
          },
      ];
      final input = indices.map((i) => cells[i]).toList();
      final packed = input.where((n) => n != 0).toList();
      for (var i = 0; i + 1 < packed.length; i++) {
        if (packed[i] == packed[i + 1]) {
          score += packed[i] * 2;
          i++;
        }
      }
      final output = merge(input);
      for (var k = 0; k < 4; k++) {
        cells[indices[k]] = output[k];
      }
    }
    final changed = before.indexed.any((e) => cells[e.$1] != e.$2);
    if (changed) spawn();
    return changed;
  }

  bool get finished =>
      !cells.contains(0) &&
      List.generate(16, (i) => i).every(
        (i) =>
            (i % 4 == 3 || cells[i] != cells[i + 1]) &&
            (i ~/ 4 == 3 || cells[i] != cells[i + 4]),
      );
}
