import 'package:flutter/material.dart';

import '../services/map_lookup.dart';
import '../services/store.dart';
import '../services/route_worker.dart';
import '../models/data.dart';
import '../widgets/common.dart';
import '../widgets/street_credits.dart';
import 'place_search_screen.dart';
import 'route_planner.dart';

class RoadDirectionsScreen extends StatefulWidget {
  const RoadDirectionsScreen({
    super.key,
    required this.store,
    this.initialFrom,
    this.offline = false,
    this.calculateOffline,
  });
  final AppStore store;
  final MapPlace? initialFrom;
  final bool offline;
  final RouteCalculator? calculateOffline;
  @override
  State<RoadDirectionsScreen> createState() => _RoadDirectionsScreenState();
}

class _RoadDirectionsScreenState extends State<RoadDirectionsScreen>
    with WidgetsBindingObserver {
  MapLookup? _lookup;
  final _worker = RouteWorker();
  MapPlace? _from, _to;
  String _mode = 'foot';
  RoadDirections? _result;
  bool _busy = false;
  int _request = 0;
  String? _packId;
  Json? _network;
  List<Json> get _packs => widget.store.packs
      .where(
        (p) =>
            p['routing'] is Map &&
            p['routing']['profile'] == 'foot' &&
            p['routing']['synthetic'] == false,
      )
      .toList();
  Json? get _pack => _packs.where((p) => p['id'] == _packId).firstOrNull;
  @override
  void initState() {
    super.initState();
    _from = widget.initialFrom;
    _packId = _packs.firstOrNull?['id'] as String?;
    _network = _pack?['routing'] as Json?;
    widget.store.addListener(_storeChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _cancel();
    _worker.dispose();
    widget.store.removeListener(_storeChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _cancel() {
    _request++;
    _worker.cancel();
    _lookup?.dispose();
    _lookup = null;
    _busy = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted && state != AppLifecycleState.resumed) setState(_cancel);
  }

  void _storeChanged() {
    if (!mounted || !widget.offline) return;
    if ((_network == null && _packs.isNotEmpty) ||
        !identical(_network, _pack?['routing'])) {
      setState(() {
        _cancel();
        _result = null;
        _packId = _packs.firstOrNull?['id'] as String?;
        _network = _pack?['routing'] as Json?;
      });
    }
  }

  Future<void> _choose(bool from) async {
    final place = await Navigator.push<MapPlace>(
      context,
      MaterialPageRoute(builder: (_) => PlaceSearchScreen(store: widget.store)),
    );
    if (!mounted || place == null) return;
    setState(() {
      if (from) {
        _from = place;
      } else {
        _to = place;
      }
      _result = null;
    });
  }

  Future<void> _calculate() async {
    if (_busy || _from == null || _to == null) return;
    final pack = _pack, from = _from!, to = _to!;
    if (widget.offline && pack == null) {
      throw const FormatException(
        'Спочатку підготуй пішохідну мережу області на карті.',
      );
    }
    final request = ++_request;
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      final RoadDirections result;
      if (widget.offline) {
        final network = pack!['routing'] as Json;
        final input = <String, dynamic>{
          'network': network,
          'fromCoordinate': from.point.toJson(),
          'toCoordinate': to.point.toJson(),
        };
        final route =
            await (widget.calculateOffline?.call(input) ??
                _worker.calculate(input));
        if (!mounted ||
            request != _request ||
            !identical(_pack?['routing'], network)) {
          return;
        }
        result = RoadDirections(
          from,
          to,
          'foot',
          route.points,
          route.meters,
          route.meters / 1.25,
          offline: true,
          source: pack['title'] as String,
          packId: pack['id'] as String,
          network: network,
          startGap: from.point.metersTo(route.points.first),
          endGap: to.point.metersTo(route.points.last),
        );
      } else {
        _lookup = MapLookup();
        result = await _lookup!.route(from, to, _mode);
      }
      if (mounted && request == _request) setState(() => _result = result);
    } on RouteCalculationCancelled {
      // Cancellation and source replacement deliberately produce no route.
    } catch (_) {
      if (request == _request) rethrow;
    } finally {
      if (mounted && request == _request) setState(() => _busy = false);
      if (request == _request) {
        _lookup?.dispose();
        _lookup = null;
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.offline ? 'Офлайн пішки' : 'Маршрут по дорогах'),
    ),
    body: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Куди вирушаємо?',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 18),
            if (widget.offline) ...[
              if (_packs.isEmpty)
                const Text(
                  'Пішохідних мереж немає. Повернися на карту → маршрут → «Підготувати шляхи області».',
                ),
              if (_packs.isNotEmpty)
                DropdownButtonFormField<String>(
                  key: ValueKey(_packId),
                  initialValue: _packId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Збережена пішохідна мережа',
                  ),
                  items: [
                    for (final pack in _packs)
                      DropdownMenuItem(
                        value: pack['id'] as String,
                        child: Text(
                          pack['title'] as String,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (id) => setState(() {
                          _cancel();
                          _packId = id;
                          _network = _pack?['routing'] as Json?;
                          _result = null;
                        }),
                ),
              const SizedBox(height: 14),
            ],
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _choose(true),
              icon: const Icon(Icons.trip_origin),
              label: Text(_from?.name ?? 'Обрати старт'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _choose(false),
              icon: const Icon(Icons.location_on_outlined),
              label: Text(_to?.name ?? 'Обрати фініш'),
            ),
            if (_from != null && _to != null)
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        final old = _from;
                        _from = _to;
                        _to = old;
                        _result = null;
                      }),
                icon: const Icon(Icons.swap_vert),
                label: const Text('Поміняти місцями'),
              ),
            if (!widget.offline) ...[
              const Section('Як рухаєшся'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in {
                    'foot': ('Пішки', Icons.directions_walk),
                    'bike': ('Велосипед', Icons.pedal_bike),
                    'car': ('Авто', Icons.directions_car),
                  }.entries)
                    ChoiceChip(
                      avatar: Icon(entry.value.$2, size: 18),
                      label: Text(entry.value.$1),
                      selected: _mode == entry.key,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() {
                              _mode = entry.key;
                              _result = null;
                            }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            Text(
              widget.offline
                  ? 'Розрахунок на пристрої за збереженими дорогами й стежками. Обери власні точки, вулицю або координати; до найближчого шляху має бути не більше 100 м. Прив’язка не означає наявність проходу до нього.'
                  : 'Розрахунок онлайн: координати старту й фінішу буде передано FOSSGIS / OpenStreetMap. Збережений результат можна показувати без мережі; для нового розрахунку потрібен інтернет.',
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed:
                  _busy ||
                      _from == null ||
                      _to == null ||
                      (widget.offline && _pack == null)
                  ? null
                  : () => guarded(context, _calculate),
              icon: const Icon(Icons.route),
              label: Text(_busy ? 'Шукаю дорогу…' : 'Побудувати маршрут'),
            ),
            StreetCredits(routing: !widget.offline),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(20),
                child: LinearProgressIndicator(),
              ),
            if (_busy)
              TextButton(
                onPressed: () => setState(_cancel),
                child: const Text('Скасувати обчислення'),
              ),
            if (_result != null) ...[
              const Section('Маршрут готовий'),
              Text(
                '${routeDistance(_result!.meters)} · близько ${(_result!.seconds / 60).ceil()} хв',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (_result!.offline)
                Text(
                  'До початку шляху: ${routeDistance(_result!.startGap)} · від кінця шляху до точки: ${routeDistance(_result!.endGap)}. Ці переходи не входять у маршрут.',
                ),
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, _result),
                icon: const Icon(Icons.map_outlined),
                label: const Text('Показати на карті'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Це розрахунок за даними доріг, без інформації про поточні перекриття та небезпеки. Орієнтовний час залежить від умов і темпу руху.',
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
