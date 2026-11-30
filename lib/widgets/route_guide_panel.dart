import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../models/route_progress.dart';
import '../models/route_network.dart';
import '../services/map_lookup.dart';
import '../screens/route_planner.dart';

class RouteGuidePanel extends StatefulWidget {
  const RouteGuidePanel({
    super.key,
    required this.route,
    required this.active,
    required this.onFix,
    this.stream,
  });
  final RoadDirections route;
  final bool active;
  final ValueChanged<RouteFix> onFix;
  final Stream<RouteFix> Function()? stream;
  @override
  State<RouteGuidePanel> createState() => _RouteGuidePanelState();
}

class _RouteGuidePanelState extends State<RouteGuidePanel>
    with WidgetsBindingObserver {
  late RouteProgress _guide;
  StreamSubscription<RouteFix>? _subscription;
  Timer? _freshness;
  RouteReading? _reading;
  RouteFix? _last;
  String? _error;
  bool _running = false, _starting = false, _stale = false;
  int _epoch = 0;
  @override
  void initState() {
    super.initState();
    _guide = RouteProgress(widget.route.points);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant RouteGuidePanel old) {
    super.didUpdateWidget(old);
    if (!widget.active || !identical(old.route, widget.route)) {
      _stop(notify: false);
      if (!identical(old.route, widget.route)) {
        _guide = RouteProgress(widget.route.points);
        _reading = null;
        _last = null;
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A foreground permission sheet may be inactive; an app switch becomes hidden/paused.
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _stop();
    }
  }

  @override
  void dispose() {
    _stop(notify: false);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _stop({bool notify = true}) {
    _epoch++;
    _subscription?.cancel().ignore();
    _subscription = null;
    _freshness?.cancel();
    _freshness = null;
    _running = false;
    _starting = false;
    if (notify && mounted) setState(() {});
  }

  Future<void> _start() async {
    if (_running || _starting || !widget.active) return;
    final epoch = ++_epoch;
    setState(() {
      _starting = true;
      _error = null;
      _stale = false;
    });
    try {
      if (widget.stream == null) {
        if (!await Geolocator.isLocationServiceEnabled()) {
          throw StateError('Увімкни геолокацію.');
        }
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          throw StateError(
            'Надай доступ до геолокації у налаштуваннях пристрою.',
          );
        }
      }
      if (!mounted || epoch != _epoch || !widget.active) return;
      _guide = RouteProgress(widget.route.points);
      _reading = null;
      _last = null;
      final fixes =
          widget.stream?.call() ??
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            ),
          ).map(
            (p) => RouteFix(
              RoutePoint(p.latitude, p.longitude),
              p.accuracy,
              p.timestamp,
            ),
          );
      _running = true;
      _subscription = fixes.listen(
        (fix) {
          if (!mounted || epoch != _epoch || !widget.active) return;
          final reading = _guide.update(fix);
          setState(() {
            _reading = reading;
            _last = fix;
            _stale = false;
          });
          if (reading.status == GuideStatus.following ||
              reading.status == GuideStatus.arrived ||
              reading.status == GuideStatus.offRoute) {
            widget.onFix(fix);
          }
        },
        onError: (Object error) {
          if (!mounted || epoch != _epoch) return;
          _stop();
          setState(
            () => _error =
                'GPS-супровід перервано. Перевір геолокацію й запусти знову.',
          );
        },
        onDone: () {
          if (mounted && epoch == _epoch) _stop();
        },
      );
      _freshness = Timer.periodic(const Duration(seconds: 5), (_) {
        if (mounted &&
            !_stale &&
            _last != null &&
            DateTime.now().difference(_last!.time) >
                const Duration(seconds: 15)) {
          setState(() => _stale = true);
        }
      });
    } catch (_) {
      if (mounted && epoch == _epoch) {
        _stop();
        setState(
          () => _error =
              'Не вдалося увімкнути GPS-супровід. Перевір дозвіл і геолокацію.',
        );
      }
    } finally {
      if (mounted && epoch == _epoch) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _reading;
    final status = !_running
        ? 'GPS-супровід вимкнений'
        : _stale
        ? 'Позиція застаріла — очікую GPS'
        : switch (r?.status) {
            GuideStatus.arrived => 'Поруч із кінцем маршруту',
            GuideStatus.offRoute =>
              'Поза маршрутом · ${routeDistance(r!.deviation)} до лінії',
            GuideStatus.inaccurate => 'Неточна позиція — очікую GPS',
            GuideStatus.stale => 'Застаріла позиція — очікую GPS',
            GuideStatus.following =>
              'Залишилося ${routeDistance(r!.remaining)}',
            null =>
              _running ? 'Очікую точну позицію GPS' : 'GPS-супровід вимкнений',
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(status, style: Theme.of(context).textTheme.titleMedium),
        if (_running && !_stale && r?.status == GuideStatus.following)
          Text(
            r!.turn == null
                ? 'Далі за лінією маршруту'
                : '${r.turn} приблизно за ${routeDistance(r.toTurn!)}',
          ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        TextButton.icon(
          onPressed: _starting
              ? null
              : _running
              ? _stop
              : _start,
          icon: Icon(_running ? Icons.gps_off : Icons.navigation_outlined),
          label: Text(
            _starting
                ? 'Вмикаю GPS…'
                : _running
                ? 'Зупинити GPS'
                : 'Почати GPS-супровід',
          ),
        ),
        const Text(
          'Підказки за геометрією лінії. При відхиленні маршрут не перераховується. У фоні або на іншій вкладці GPS зупиняється.',
          style: TextStyle(fontSize: 12),
        ),
      ],
    );
  }
}
