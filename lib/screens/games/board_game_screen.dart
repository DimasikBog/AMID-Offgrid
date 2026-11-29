import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/games/board_games.dart';
import 'game_layout.dart';

class BoardGameScreen extends StatefulWidget {
  const BoardGameScreen({super.key, required this.id});
  final String id;
  @override
  State<BoardGameScreen> createState() => _BoardGameScreenState();
}

class _BoardGameScreenState extends State<BoardGameScreen> {
  Noughts noughts = Noughts();
  SlidePuzzle slide = SlidePuzzle();
  MergePuzzle merge = MergePuzzle();
  LightsPuzzle lights = LightsPuzzle();
  void reset() => setState(() {
    noughts = Noughts();
    slide = SlidePuzzle();
    merge = MergePuzzle();
    lights = LightsPuzzle();
  });
  void move(int d) => setState(() => merge.move(d));
  @override
  Widget build(BuildContext context) {
    final isMerge = widget.id == 'merge';
    final (title, rules, status, grid) = switch (widget.id) {
      'noughts' => (
        'Хрестики-нулики',
        'Двоє на одному пристрої. Збери три символи в ряд.',
        noughts.winner.isNotEmpty
            ? 'Переміг ${noughts.winner}'
            : noughts.finished
            ? 'Нічия'
            : 'Хід: ${noughts.turn}',
        GameGrid(
          count: 9,
          columns: 3,
          label: (i) => noughts.cells[i],
          tap: (i) =>
              () => setState(() => noughts.play(i)),
        ),
      ),
      'slide' => (
        'П’ятнашки',
        'Переміщуй плитки біля порожньої клітинки. Склади числа від 1 до 15.',
        slide.solved
            ? 'Складено! Ходів: ${slide.moves}'
            : 'Ходів: ${slide.moves}',
        GameGrid(
          count: 16,
          columns: 4,
          label: (i) => slide.cells[i] == 0 ? '' : slide.cells[i].toString(),
          tap: (i) =>
              () => setState(() => slide.move(i)),
        ),
      ),
      'lights' => (
        'Вимкни світло',
        'Натискання перемикає клітинку та її сусідів. Зроби все поле порожнім.',
        lights.solved
            ? 'Усе вимкнено! Ходів: ${lights.moves}'
            : 'Ходів: ${lights.moves}',
        GameGrid(
          count: 25,
          columns: 5,
          label: (i) => lights.cells[i] ? 'Увімкнено' : '',
          icon: (i) => lights.cells[i] ? Icons.lightbulb_outline : null,
          selected: (i) => lights.cells[i],
          tap: (i) =>
              () => setState(() => lights.toggle(i)),
        ),
      ),
      _ => (
        '2048',
        'Зсувай плитки стрілками. Однакові числа об’єднуються. Клавіатура теж працює.',
        merge.finished
            ? 'Ходів немає. Рахунок: ${merge.score}'
            : 'Рахунок: ${merge.score}',
        GameGrid(
          count: 16,
          columns: 4,
          interactive: false,
          label: (i) => merge.cells[i] == 0 ? '' : merge.cells[i].toString(),
          selected: (i) => merge.cells[i] >= 128,
          tap: (i) => () {},
        ),
      ),
    };
    return CallbackShortcuts(
      bindings: isMerge
          ? {
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  move(0),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () => move(1),
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  move(2),
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  move(3),
            }
          : {},
      child: Focus(
        autofocus: true,
        child: GameLayout(
          title: title,
          rules: rules,
          status: status,
          restart: reset,
          child: Column(
            children: [
              grid,
              if (isMerge) ...[
                const SizedBox(height: 16),
                DirectionPad(move: move),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
