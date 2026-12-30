import 'package:flutter/material.dart';

import '../models/data.dart';
import '../services/services.dart';
import '../services/store.dart';
import '../widgets/common.dart';
import 'basic.dart';

class SurvivalScreen extends StatelessWidget {
  const SurvivalScreen({super.key, required this.services});

  final Services services;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Посібник з виживання')),
    body: ListenableBuilder(
      listenable: services.store,
      builder: (context, _) {
        final chapters =
            services.store.articles
                .where(
                  (article) =>
                      article.packId == AppStore.starterId &&
                      article.key.startsWith(
                        '${AppStore.starterId}::survival-',
                      ),
                )
                .toList()
              ..sort((a, b) => a.key.compareTo(b.key));
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                Panel(
                  child: Text(
                    chapters.isEmpty
                        ? 'Вбудований довідник відсутній. Перевір свої пакети у бібліотеці.'
                        : 'Розділів: ${chapters.length}. Текст і вправи доступні без інтернету. Зовнішні джерела наведені для перевірки, коли буде зв’язок.',
                  ),
                ),
                for (final (index, chapter) in chapters.indexed)
                  _ChapterTile(
                    chapter: chapter,
                    number: index + 1,
                    favorite: services.store.favoriteKeys.contains(chapter.key),
                    onTap: () => openArticle(
                      context,
                      chapter,
                      services,
                      (_) {},
                      readerOnly: true,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile({
    required this.chapter,
    required this.number,
    required this.favorite,
    required this.onTap,
  });

  final Article chapter;
  final int number;
  final bool favorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    key: ValueKey(chapter.key),
    leading: ExcludeSemantics(child: CircleAvatar(child: Text('$number'))),
    title: Text(chapter.title.replaceFirst(RegExp(r'^\d{2}\. '), '')),
    trailing: Icon(
      favorite ? Icons.star_rounded : Icons.chevron_right_rounded,
      semanticLabel: favorite ? 'В обраному' : null,
    ),
    onTap: onTap,
  );
}
