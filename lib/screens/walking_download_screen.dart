import 'package:flutter/material.dart';

import '../models/street_map.dart';
import '../models/walking_network.dart';
import '../services/backup_codec.dart';
import '../services/store.dart';
import '../services/walking_download.dart';
import '../widgets/common.dart';

class WalkingDownloadScreen extends StatefulWidget {
  const WalkingDownloadScreen({
    super.key,
    required this.store,
    required this.bounds,
    this.download,
  });
  final AppStore store;
  final StreetBounds bounds;
  final WalkingDownload? download;
  @override
  State<WalkingDownloadScreen> createState() => _WalkingDownloadScreenState();
}

class _WalkingDownloadScreenState extends State<WalkingDownloadScreen>
    with WidgetsBindingObserver {
  final _title = TextEditingController(text: 'Пішохідні шляхи');
  late final _download = widget.download ?? WalkingDownload();
  bool _busy = false, _cancelled = false;
  String? _error;
  String _endpoint = walkingEndpoint;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _cancel() {
    _cancelled = true;
    _download.cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _cancel();
  }

  @override
  void dispose() {
    _cancel();
    _download.dispose();
    _title.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _prepare() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _cancelled = false;
    });
    void check() {
      if (!mounted || _cancelled) throw const OperationCancelled();
    }

    try {
      final pack = await _download.download(
        widget.bounds,
        _title.text,
        endpoint: _endpoint,
      );
      check();
      await widget.store.importKnowledge(pack, checkActive: check);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is OperationCancelled
              ? 'Підготовку скасовано. Можна спробувати знову.'
              : e.toString().replaceFirst(
                  RegExp(r'^(FormatException|Bad state|TimeoutException):\s*'),
                  '',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? problem;
    try {
      walkingQuery(widget.bounds);
    } on FormatException catch (e) {
      problem = e.message.toString();
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Підготувати шляхи офлайн')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Icon(Icons.hiking, size: 48),
              const Section('Маршрути пішки без інтернету'),
              const Text(
                'Збережи пішохідні дороги й стежки видимої області. Після підготовки нові маршрути рахуються на пристрої. Зображення вулиць завантажуються окремо через шари карти.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _title,
                enabled: !_busy,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Назва області'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _endpoint,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Сервер підготовки шляхів',
                ),
                items: [
                  for (final e in walkingEndpoints.entries)
                    DropdownMenuItem(value: e.value, child: Text(e.key)),
                ],
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _endpoint = value!),
              ),
              if (_endpoint == walkingEuropeEndpoint) ...[
                const SizedBox(height: 12),
                const Text(
                  'Це джерело охоплює Європу за регіональним набором Geofabrik. Поза покриттям даних може не бути. Оператор зберігає IP і запити з межами області до 14 днів. Використовуй його лише для попередньої підготовки; під час офлайн-маршруту сервер не потрібний.',
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Область: ${widget.bounds.south.toStringAsFixed(4)}, ${widget.bounds.west.toStringAsFixed(4)} — ${widget.bounds.north.toStringAsFixed(4)}, ${widget.bounds.east.toStringAsFixed(4)}',
              ),
              const SizedBox(height: 12),
              const Text(
                'Натискання «Підготувати» надішле межі області Overpass API. Координати старту й фінішу для офлайн-маршруту сервісу не передаються. До 25 км² і 10 000 вузлів; щільну область може знадобитися зменшити.',
              ),
              const SizedBox(height: 12),
              const Text(
                'Це пішохідний профіль. Закриті, приватні, умовні проходи й непідтримувані складні стежки пропускаються. Позначення на місцевості мають пріоритет; поточні перекриття можуть бути відсутні в OSM.',
              ),
              const SizedBox(height: 12),
              const Text(walkingLicense),
              const SizedBox(height: 12),
              const Text(
                'Якщо джерело недоступне, у «Пакетах» можна імпортувати підготовлений файл OSM JSON із вузлами й дорогами. Після імпорту пішохідний розрахунок також працює без інтернету.',
              ),
              if (problem != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(problem),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy || problem != null ? null : _prepare,
                icon: const Icon(Icons.download_for_offline_outlined),
                label: Text(_busy ? 'Готую шляхи…' : 'Підготувати'),
              ),
              if (_busy) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
                TextButton(onPressed: _cancel, child: const Text('Скасувати')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
