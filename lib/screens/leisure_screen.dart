import 'package:flutter/material.dart';

import '../services/music_library.dart';
import 'games/board_game_screen.dart';
import 'games/mind_game_screen.dart';
import 'games/timed_game_screen.dart';
import 'music_screen.dart';

const offlineGames = [
  ('noughts', 'Хрестики-нулики', 'Для двох · Три в ряд', Icons.close),
  ('memory', 'Знайди пари', 'Пам’ять · 8 пар', Icons.style_outlined),
  ('merge', '2048', 'Об’єднуй однакові плитки', Icons.grid_4x4),
  ('mines', 'Сапер', 'Логіка · Поле 8×8', Icons.flag_outlined),
  ('slide', 'П’ятнашки', 'Склади числа від 1 до 15', Icons.apps),
  ('sudoku', 'Судоку', 'Цифри · Поле 9×9', Icons.border_all),
  ('snake', 'Змійка', 'Збирай їжу · Бережись стін', Icons.gesture),
  (
    'sequence',
    'Повтори ритм',
    'Запам’ятовуй послідовності',
    Icons.touch_app_outlined,
  ),
  ('lights', 'Вимкни світло', 'Перемикай клітинки', Icons.lightbulb_outline),
  ('word', 'Вгадай слово', 'Українські слова · 7 помилок', Icons.abc),
];

class LeisureScreen extends StatelessWidget {
  const LeisureScreen({super.key, required this.music});
  final MusicLibrary music;
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Text(
            'Ігри та музика',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const TabBar(
          tabs: [
            Tab(icon: Icon(Icons.sports_esports_outlined), text: 'Ігри'),
            Tab(icon: Icon(Icons.music_note_outlined), text: 'Музика'),
          ],
        ),
        Expanded(
          child: TabBarView(
            children: [
              const GamesShelf(),
              MusicScreen(library: music),
            ],
          ),
        ),
      ],
    ),
  );
}

class GamesShelf extends StatelessWidget {
  const GamesShelf({super.key});
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        '10 ігор уже всередині',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      const Text(
        'Працюють без мережі, акаунта й реклами. Після закриття гри партія починається заново.',
      ),
      const SizedBox(height: 16),
      for (final game in offlineGames)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ListTile(
              key: ValueKey('offline-game-${game.$1}'),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              leading: Icon(
                game.$4,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(game.$2),
              subtitle: Text(game.$3),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ['noughts', 'slide', 'merge', 'lights'].contains(game.$1)
                      ? BoardGameScreen(id: game.$1)
                      : ['snake', 'sequence'].contains(game.$1)
                      ? TimedGameScreen(snake: game.$1 == 'snake')
                      : MindGameScreen(id: game.$1),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
