import 'package:flutter/material.dart';

import '../services/music_library.dart';
import 'common.dart';

class MusicPlayerPanel extends StatelessWidget {
  const MusicPlayerPanel({super.key, required this.library});
  final MusicLibrary library;
  String time(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) {
    final track = library.current;
    if (track == null) return const SizedBox.shrink();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(track.title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(track.artist),
          if (library.duration > Duration.zero)
            Slider(
              semanticFormatterCallback: (v) => '${(v / 1000).round()} секунд',
              value: library.position.inMilliseconds.toDouble().clamp(
                0,
                library.duration.inMilliseconds.toDouble(),
              ),
              max: library.duration.inMilliseconds.toDouble(),
              onChanged: library.busy
                  ? null
                  : (v) => guarded(
                      context,
                      () => library.seek(Duration(milliseconds: v.round())),
                    ),
            ),
          Text('${time(library.position)} / ${time(library.duration)}'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                onPressed: library.busy
                    ? null
                    : () => guarded(context, () => library.next(-1)),
                tooltip: 'Попередній трек',
                icon: const Icon(Icons.skip_previous),
              ),
              FilledButton.icon(
                onPressed: library.busy
                    ? null
                    : () => guarded(
                        context,
                        library.playing ? library.pause : library.resume,
                      ),
                icon: Icon(library.playing ? Icons.pause : Icons.play_arrow),
                label: Text(library.playing ? 'Пауза' : 'Грати'),
              ),
              IconButton(
                onPressed: library.busy
                    ? null
                    : () => guarded(context, () => library.next(1)),
                tooltip: 'Наступний трек',
                icon: const Icon(Icons.skip_next),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
