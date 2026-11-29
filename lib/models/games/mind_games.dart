import 'dart:math';

class MemoryPairs {
  MemoryPairs([Random? random])
    : cards = [
        for (var i = 0; i < 8; i++) ...[i, i],
      ]..shuffle(random ?? Random());
  final List<int> cards;
  final matched = <int>{};
  final open = <int>[];
  int moves = 0;
  bool get finished => matched.length == cards.length;
  bool flip(int i) {
    if (i < 0 ||
        i >= cards.length ||
        open.length == 2 ||
        matched.contains(i) ||
        open.contains(i)) {
      return false;
    }
    open.add(i);
    if (open.length == 2) {
      moves++;
      if (cards[open.first] == cards[open.last]) {
        matched.addAll(open);
        open.clear();
      }
    }
    return true;
  }

  void hide() => open.clear();
}

class MineField {
  MineField([Random? random]) : random = random ?? Random();
  final Random random;
  final mines = <int>{}, revealed = <int>{}, flags = <int>{};
  bool lost = false, started = false;
  bool get won => !lost && revealed.length == 54;
  bool get finished => lost || won;
  List<int> around(int i) => [
    for (var j = 0; j < 64; j++)
      if (j != i && (i ~/ 8 - j ~/ 8).abs() <= 1 && (i % 8 - j % 8).abs() <= 1)
        j,
  ];
  int nearby(int i) => around(i).where(mines.contains).length;
  void flag(int i) {
    if (i < 0 || i >= 64 || finished || revealed.contains(i)) return;
    if (!flags.remove(i) && flags.length < 10) flags.add(i);
  }

  void reveal(int i) {
    if (i < 0 ||
        i >= 64 ||
        finished ||
        flags.contains(i) ||
        revealed.contains(i)) {
      return;
    }
    if (!started) {
      final safe = {i, ...around(i)};
      final candidates = [
        for (var j = 0; j < 64; j++)
          if (!safe.contains(j)) j,
      ]..shuffle(random);
      mines.addAll(candidates.take(10));
      started = true;
    }
    if (mines.contains(i)) {
      lost = true;
      return;
    }
    final pending = [i];
    while (pending.isNotEmpty) {
      final j = pending.removeLast();
      if (flags.contains(j) || !revealed.add(j)) continue;
      if (nearby(j) == 0) {
        pending.addAll(
          around(j).where((n) => !mines.contains(n) && !revealed.contains(n)),
        );
      }
    }
  }
}

class SudokuPuzzle {
  SudokuPuzzle([Random? random]) {
    final digits = List.generate(9, (i) => i + 1)..shuffle(random ?? Random());
    const puzzle =
        '530070000600195000098000060800060003400803001700020006060000280000419005000080079';
    const answer =
        '534678912672195348198342567859761423426853791713924856961537284287419635345286179';
    for (var i = 0; i < 81; i++) {
      final n = int.parse(puzzle[i]);
      cells.add(n == 0 ? 0 : digits[n - 1]);
      fixed.add(n != 0);
      solution.add(digits[int.parse(answer[i]) - 1]);
    }
  }
  final cells = <int>[], solution = <int>[];
  final fixed = <bool>[];
  bool get solved => cells.indexed.every((e) => e.$2 == solution[e.$1]);
  bool correct(int i) => cells[i] == 0 || cells[i] == solution[i];
  bool set(int i, int n) {
    if (i < 0 || i >= 81 || n < 0 || n > 9 || fixed[i] || solved) return false;
    cells[i] = n;
    return true;
  }
}

class WordPuzzle {
  WordPuzzle([Random? random])
    : word = words[(random ?? Random()).nextInt(words.length)];
  static const alphabet = 'АБВГҐДЕЄЖЗИІЇЙКЛМНОПРСТУФХЦЧШЩЬЮЯ';
  static const words = [
    'КАРПАТИ',
    'МАНДРІВКА',
    'МУЗИКА',
    'ПОЛОНИНА',
    'КОМПАС',
    'ДОРОГА',
    'СМЕРЕКА',
    'ДЖЕРЕЛО',
    'БІБЛІОТЕКА',
    'СОНЦЕ',
    'ВОДОСПАД',
    'СТЕЖИНА',
    'СВІТАНОК',
    'ГОРИЗОНТ',
    'ПРИГОДА',
    'ВИШИВАНКА',
    'ПРОСТІР',
    'ОКЕАН',
    'КРИНИЦЯ',
    'ЛІХТАР',
  ];
  final String word;
  final guessed = <String>{};
  int get mistakes => guessed.where((c) => !word.contains(c)).length;
  bool get won => word.split('').every(guessed.contains);
  bool get finished => won || mistakes >= 7;
  String get display => word
      .split('')
      .map((c) => guessed.contains(c) || finished ? c : '＿')
      .join(' ');
  void guess(String c) {
    if (!finished && c.length == 1 && alphabet.contains(c)) guessed.add(c);
  }
}

class SnakeGame {
  SnakeGame([Random? random]) : random = random ?? Random() {
    food = nextFood();
  }
  final Random random;
  final body = <int>[55, 54, 53];
  int direction = 2, pending = 2, food = 0, score = 0;
  bool finished = false;
  int nextFood() {
    final free = [
      for (var i = 0; i < 100; i++)
        if (!body.contains(i)) i,
    ];
    return free.isEmpty ? -1 : free[random.nextInt(free.length)];
  }

  void steer(int value) {
    if (value >= 0 && value < 4 && (value - direction).abs() != 2) {
      pending = value;
    }
  }

  void step() {
    if (finished) return;
    direction = pending;
    final head = body.first;
    final row =
        head ~/ 10 +
        (direction == 1
            ? -1
            : direction == 3
            ? 1
            : 0);
    final col =
        head % 10 +
        (direction == 0
            ? -1
            : direction == 2
            ? 1
            : 0);
    final next = row * 10 + col, eating = next == food;
    if (row < 0 ||
        row >= 10 ||
        col < 0 ||
        col >= 10 ||
        body.take(body.length - (eating ? 0 : 1)).contains(next)) {
      finished = true;
      return;
    }
    body.insert(0, next);
    if (eating) {
      score++;
      food = nextFood();
      if (food < 0) finished = true;
    } else {
      body.removeLast();
    }
  }
}

class SequenceGame {
  SequenceGame([Random? random]) : random = random ?? Random();
  final Random random;
  final sequence = <int>[];
  int position = 0;
  bool lost = false;
  void nextRound() {
    if (!lost) {
      sequence.add(random.nextInt(4));
      position = 0;
    }
  }

  bool press(int i) {
    if (lost || sequence.isEmpty || position >= sequence.length) return false;
    if (sequence[position] != i) {
      lost = true;
      return false;
    }
    position++;
    return true;
  }

  bool get completed => sequence.isNotEmpty && position == sequence.length;
}
