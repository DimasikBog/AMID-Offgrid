import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/games/mind_games.dart';
import 'game_layout.dart';

class MindGameScreen extends StatefulWidget {
  const MindGameScreen({super.key, required this.id});
  final String id;
  @override
  State<MindGameScreen> createState() => _MindGameScreenState();
}

class _MindGameScreenState extends State<MindGameScreen> {
  MemoryPairs memory = MemoryPairs();
  MineField mines = MineField();
  SudokuPuzzle sudoku = SudokuPuzzle();
  WordPuzzle word = WordPuzzle();
  Timer? timer;
  bool flagging = false;
  int selected = 0;
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void reset() => setState(() {
    timer?.cancel();
    memory = MemoryPairs();
    mines = MineField();
    sudoku = SudokuPuzzle();
    word = WordPuzzle();
    selected = 0;
    flagging = false;
  });
  void flip(int i) {
    setState(() => memory.flip(i));
    if (memory.open.length == 2) {
      timer?.cancel();
      timer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(memory.hide);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (widget.id) {
      case 'memory':
        return GameLayout(
          title: 'Знайди пари',
          rules: 'Відкривай по дві картки й запам’ятовуй символи.',
          status: memory.finished
              ? 'Усі пари знайдено! Спроб: ${memory.moves}'
              : 'Пар: ${memory.matched.length ~/ 2}/8 · Спроб: ${memory.moves}',
          restart: reset,
          child: GameGrid(
            count: 16,
            columns: 4,
            label: (i) => memory.matched.contains(i) || memory.open.contains(i)
                ? [
                    'Сонце',
                    'Парасолька',
                    'Зірка',
                    'Нота',
                    'Листок',
                    'Ромб',
                    'Серце',
                    'Місяць',
                  ][memory.cards[i]]
                : '?',
            icon: (i) => memory.matched.contains(i) || memory.open.contains(i)
                ? [
                    Icons.wb_sunny_outlined,
                    Icons.umbrella_outlined,
                    Icons.star_outline,
                    Icons.music_note,
                    Icons.eco_outlined,
                    Icons.diamond_outlined,
                    Icons.favorite_border,
                    Icons.nightlight_round,
                  ][memory.cards[i]]
                : null,
            selected: (i) => memory.matched.contains(i),
            tap: (i) =>
                () => flip(i),
          ),
        );
      case 'mines':
        return GameLayout(
          title: 'Сапер',
          rules: 'Поле 8×8, десять мін. Перший хід безпечний. Увімкни прапорці для позначення мін.',
          status: mines.lost
              ? 'Міна! Спробуй ще раз.'
              : mines.won
              ? 'Усе поле розміновано!'
              : 'Прапорців: ${mines.flags.length}/10',
          restart: reset,
          actions: [
            FilterChip(
              label: const Text('Режим прапорця'),
              selected: flagging,
              onSelected: (v) => setState(() => flagging = v),
            ),
          ],
          child: GameGrid(
            count: 64,
            columns: 8,
            label: (i) => mines.lost && mines.mines.contains(i)
                ? 'Міна'
                : mines.flags.contains(i)
                ? 'Прапорець'
                : mines.revealed.contains(i)
                ? (mines.nearby(i) == 0 ? '·' : '${mines.nearby(i)}')
                : '',
            icon: (i) => mines.lost && mines.mines.contains(i)
                ? Icons.warning_amber
                : mines.flags.contains(i)
                ? Icons.flag
                : null,
            selected: mines.revealed.contains,
            tap: (i) =>
                () =>
                    setState(() => flagging ? mines.flag(i) : mines.reveal(i)),
          ),
        );
      case 'sudoku':
        return GameLayout(
          title: 'Судоку',
          rules: 'Заповни рядки, стовпці та квадрати 3×3 цифрами 1–9. Обери клітинку, потім цифру. Початкові підказки незмінні.',
          status: sudoku.solved
              ? 'Судоку розв’язано!'
              : !sudoku.correct(selected)
              ? 'Ця цифра не підходить. Можна стерти або замінити.'
              : 'Клітинка: ${selected + 1}${sudoku.fixed[selected] ? ' · підказка' : ''}',
          restart: reset,
          child: Column(
            children: [
              GameGrid(
                count: 81,
                columns: 9,
                label: (i) => sudoku.cells[i] == 0 ? '' : '${sudoku.cells[i]}',
                selected: (i) => i == selected,
                tap: (i) =>
                    () => setState(() => selected = i),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (var n = 0; n <= 9; n++)
                    OutlinedButton(
                      onPressed: sudoku.fixed[selected]
                          ? null
                          : () => setState(() => sudoku.set(selected, n)),
                      child: Text(n == 0 ? 'Стерти' : '$n'),
                    ),
                ],
              ),
            ],
          ),
        );
      default:
        return GameLayout(
          title: 'Вгадай слово',
          rules: 'Українські слова про мандрівки й природу. Можна зробити до семи помилок.',
          status: word.won
              ? 'Слово відгадано!'
              : word.finished
              ? 'Слово: ${word.word}'
              : 'Помилок: ${word.mistakes}/7',
          restart: reset,
          child: Column(
            children: [
              Text(
                word.display,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final c in WordPuzzle.alphabet.split(''))
                    OutlinedButton(
                      onPressed: word.finished || word.guessed.contains(c)
                          ? null
                          : () => setState(() => word.guess(c)),
                      child: Text(c),
                    ),
                ],
              ),
            ],
          ),
        );
    }
  }
}
