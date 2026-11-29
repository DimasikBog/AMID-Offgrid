import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/music.dart';
import '../services/music_library.dart';
import '../widgets/common.dart';
import '../widgets/music_player_panel.dart';

class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key, required this.library});
  final MusicLibrary library;
  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  final query = TextEditingController(text: 'piano');
  List<MusicTrack> results = [];
  int? nextOffset;
  String? searched, error;
  bool loaded = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      await widget.library.initialize();
      if (mounted) {
        setState(() {
          loaded = true;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Не вдалося відкрити музичне сховище.');
      }
    }
  }

  Future<void> search({bool more = false}) async {
    final text = more ? searched! : query.text.trim();
    if (text.isEmpty) return;
    try {
      final page = await widget.library.search(
        text,
        offset: more ? nextOffset ?? 0 : 0,
      );
      if (mounted) {
        setState(() {
          results = more ? [...results, ...page.tracks] : page.tracks;
          nextOffset = results.length >= 200 ? null : page.nextOffset;
          searched = text;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> download(MusicTrack track) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Зберегти для офлайн?'),
        content: SingleChildScrollView(
          child: Text(
            '${track.title}\n${track.artist}\nЛіцензія: ${track.license}\n\nДжерело: Wikimedia Commons. Один трек — до 32 MiB. Дані завантажаться через мережу. Посилання на джерело й ліцензію збережуться з файлом.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Скасувати'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Завантажити'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await guarded(context, () => widget.library.download(track));
    }
  }

  Future<void> remove(MusicTrack track) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Видалити трек з AMID?'),
        content: Text(track.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Залишити'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Видалити'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await guarded(context, () => widget.library.delete(track));
    }
  }

  Future<void> details(MusicTrack track) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Джерело та ліцензія'),
      content: SingleChildScrollView(
        child: Text(
          '${track.title}\n${track.artist}\n${track.license}\n${track.source}\n${track.licenseUrl}\n${track.bytes} байтів${track.sha256.isEmpty ? '' : '\nSHA-256: ${track.sha256}'}',
        ),
      ),
      actions: [
        if (track.source.startsWith('https://commons.wikimedia.org/'))
          TextButton(
            onPressed: () => guarded(
              context,
              () => launchUrl(
                Uri.parse(track.source),
                mode: LaunchMode.externalApplication,
              ),
            ),
            child: const Text('Джерело'),
          ),
        if (track.licenseUrl.startsWith('https://creativecommons.org/'))
          TextButton(
            onPressed: () => guarded(
              context,
              () => launchUrl(
                Uri.parse(track.licenseUrl),
                mode: LaunchMode.externalApplication,
              ),
            ),
            child: const Text('Ліцензія'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Закрити'),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.library,
    builder: (context, _) {
      final library = widget.library;
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Моя музика', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text(
            'Додай MP3, M4A, WAV, Ogg або FLAC із «Файлів» чи збережи запис із відкритого каталогу. MP3 і WAV — найпростіші для сумісності. Без реклами й підписки.',
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: library.busy || !loaded
                    ? null
                    : () => guarded(context, library.importFile),
                icon: const Icon(Icons.audio_file_outlined),
                label: const Text('Додати з файлів'),
              ),
              if (library.busy)
                OutlinedButton(
                  onPressed: library.canCancel ? library.cancel : null,
                  child: const Text('Скасувати дію'),
                ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            if (!loaded)
              TextButton(onPressed: load, child: const Text('Повторити')),
          ],
          if (library.busy)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: LinearProgressIndicator(),
            ),
          const SizedBox(height: 16),
          MusicPlayerPanel(library: library),
          Section('На пристрої · ${library.tracks.length}'),
          if (loaded && library.tracks.isEmpty)
            const Text(
              'Треків ще немає. Імпортуй власний файл або знайди музику нижче.',
            ),
          for (final track in library.tracks)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: IconButton(
                onPressed: library.busy
                    ? null
                    : () => guarded(context, () => library.play(track)),
                tooltip: 'Грати ${track.title}',
                icon: Icon(
                  library.currentId == track.id && library.playing
                      ? Icons.graphic_eq
                      : Icons.play_circle_outline,
                ),
              ),
              title: Text(track.title),
              subtitle: Text(
                '${track.artist} · ${(track.bytes / 1024 / 1024).toStringAsFixed(1)} MiB',
              ),
              onTap: () => details(track),
              trailing: IconButton(
                onPressed: library.busy ? null : () => remove(track),
                tooltip: 'Видалити ${track.title}',
                icon: const Icon(Icons.delete_outline),
              ),
            ),
          const Section('Відкрита музика · Wikimedia Commons'),
          const Text(
            'Пошук потребує мережі й надсилає запит Wikimedia Commons. Каталог містить вільні записи, а не всі комерційні пісні. Перед завантаженням перевір джерело та умови ліцензії.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: query,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Виконавець, назва або жанр',
              hintText: 'piano, folk, ambient',
            ),
            onSubmitted: library.busy ? null : (_) => search(),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: library.busy ? null : search,
                icon: const Icon(Icons.search),
                label: const Text('Шукати онлайн'),
              ),
              for (final genre in ['piano', 'folk', 'jazz', 'ambient'])
                ActionChip(
                  label: Text(genre),
                  onPressed: library.busy
                      ? null
                      : () {
                          query.text = genre;
                          search();
                        },
                ),
            ],
          ),
          if (searched != null && results.isEmpty && !library.busy)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Text(
                'Підхожих відкритих записів не знайдено. Спробуй іншу назву або англійське слово.',
              ),
            ),
          for (final track in results)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(track.title),
              subtitle: Text('${track.artist}\n${track.license}'),
              isThreeLine: true,
              onTap: () => details(track),
              trailing: IconButton(
                onPressed: library.busy ? null : () => download(track),
                tooltip: 'Зберегти офлайн ${track.title}',
                icon: const Icon(Icons.download_outlined),
              ),
            ),
          if (nextOffset != null)
            TextButton(
              onPressed: library.busy ? null : () => search(more: true),
              child: const Text('Ще результати'),
            ),
          const SizedBox(height: 20),
          const Text(
            'Ліміт: 32 MiB на трек, 200 треків або 512 MiB загалом. Аудіо зберігається окремо від JSON-копій і спільне для цього пристрою. Збережи оригінали. Відтворення — коли програма відкрита; при згортанні вмикається пауза. Очищення даних браузера може видалити музику.',
          ),
        ],
      );
    },
  );
}
