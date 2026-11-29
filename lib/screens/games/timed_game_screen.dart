import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/games/mind_games.dart';
import 'game_layout.dart';

class TimedGameScreen extends StatefulWidget {
  const TimedGameScreen({super.key, required this.snake});
  final bool snake;
  @override
  State<TimedGameScreen> createState() => _TimedGameScreenState();
}

class _TimedGameScreenState extends State<TimedGameScreen>
    with WidgetsBindingObserver {
  SnakeGame snake = SnakeGame();
  SequenceGame sequence = SequenceGame();
  Timer? timer;
  bool running = false, showing = false;
  int? flash;
  int epoch = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    epoch++;
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      epoch++;
      timer?.cancel();
      setState(() {
        running = false;
        showing = false;
        flash = null;
      });
    }
  }

  void reset() {
    epoch++;
    timer?.cancel();
    setState(() {
      snake = SnakeGame();
      sequence = SequenceGame();
      running = false;
      showing = false;
      flash = null;
    });
  }

  void toggle() {
    if (snake.finished) return;
    setState(() => running = !running);
    timer?.cancel();
    if (running) {
      timer = Timer.periodic(const Duration(milliseconds: 280), (_) {
        if (mounted) {
          setState(() {
            snake.step();
            if (snake.finished) {
              timer?.cancel();
              running = false;
            }
          });
        }
      });
    }
  }

  Future<void> demonstrate() async {
    final token = ++epoch;
    sequence.position = 0;
    setState(() => showing = true);
    for (final value in sequence.sequence) {
      if (!mounted || token != epoch) return;
      setState(() => flash = value);
      await Future<void>.delayed(const Duration(milliseconds: 550));
      if (!mounted || token != epoch) return;
      setState(() => flash = null);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    if (mounted && token == epoch) setState(() => showing = false);
  }

  void press(int i) {
    if (showing || sequence.sequence.isEmpty || sequence.lost) return;
    setState(() => sequence.press(i));
    if (sequence.completed) {
      sequence.nextRound();
      unawaited(demonstrate());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.snake) {
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              snake.steer(0),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
              snake.steer(1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              snake.steer(2),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              snake.steer(3),
          const SingleActivator(LogicalKeyboardKey.space): toggle,
        },
        child: Focus(
          autofocus: true,
          child: GameLayout(
            title: 'Змійка',
            rules: 'Збирай кружечки, уникай стін і себе. Стрілки або кнопки — напрямок, пробіл — пауза. При згортанні гра зупиняється.',
            status: snake.finished
                ? 'Гру завершено. Рахунок: ${snake.score}'
                : 'Рахунок: ${snake.score} · ${running ? 'Граємо' : 'Пауза'}',
            restart: reset,
            actions: [
              FilledButton(
                onPressed: snake.finished ? null : toggle,
                child: Text(running ? 'Пауза' : 'Грати'),
              ),
            ],
            child: Column(
              children: [
                GameGrid(
                  count: 100,
                  columns: 10,
                  label: (i) => i == snake.food
                      ? 'Їжа'
                      : i == snake.body.first
                      ? 'Голова'
                      : '',
                  interactive: false,
                  icon: (i) => i == snake.food
                      ? Icons.circle_outlined
                      : i == snake.body.first
                      ? Icons.navigation
                      : null,
                  selected: snake.body.contains,
                  tap: (i) => () {},
                ),
                const SizedBox(height: 16),
                DirectionPad(move: snake.steer),
              ],
            ),
          ),
        ),
      );
    }
    final colors = Theme.of(context).colorScheme;
    return GameLayout(
      title: 'Повтори ритм',
      rules: 'Запам’ятай послідовність підсвічених номерів і повтори натисканнями. Кожен раунд додає один крок.',
      status: sequence.lost
          ? 'Помилка. Досягнуто раунду ${sequence.sequence.length}.'
          : showing
          ? 'Дивись на послідовність…'
          : sequence.sequence.isEmpty
          ? 'Натисни «Почати».'
          : 'Твоя черга · Раунд ${sequence.sequence.length} · ${sequence.position}/${sequence.sequence.length}',
      restart: reset,
      actions: [
        OutlinedButton(
          onPressed: showing || sequence.lost
              ? null
              : () {
                  if (sequence.sequence.isEmpty) sequence.nextRound();
                  unawaited(demonstrate());
                },
          child: Text(sequence.sequence.isEmpty ? 'Почати' : 'Показати ще раз'),
        ),
      ],
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (var i = 0; i < 4; i++)
            SizedBox(
              width: 110,
              height: 110,
              child: FilledButton.tonal(
                onPressed: showing || sequence.lost || sequence.sequence.isEmpty
                    ? null
                    : () => press(i),
                style: FilledButton.styleFrom(
                  backgroundColor: flash == i ? colors.primary : null,
                  disabledBackgroundColor: flash == i ? colors.primary : null,
                  disabledForegroundColor: flash == i ? colors.onPrimary : null,
                ),
                child: Text('${i + 1}', style: const TextStyle(fontSize: 28)),
              ),
            ),
        ],
      ),
    );
  }
}
