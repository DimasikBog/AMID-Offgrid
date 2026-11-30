import 'dart:math' as math;

import 'route_network.dart';

class RouteFix {
  const RouteFix(this.point, this.accuracy, this.time);
  final RoutePoint point;
  final double accuracy;
  final DateTime time;
}

enum GuideStatus { following, offRoute, inaccurate, stale, arrived }

class RouteReading {
  const RouteReading(
    this.status,
    this.remaining,
    this.deviation, {
    this.turn,
    this.toTurn,
  });
  final GuideStatus status;
  final double remaining, deviation;
  final String? turn;
  final double? toTurn;
}

class RouteProgress {
  RouteProgress(List<RoutePoint> points) : points = List.unmodifiable(points) {
    if (points.length < 2 || points.length > 120000) {
      throw const FormatException('Некоректна лінія маршруту.');
    }
    for (final p in points) {
      RoutePoint.parse(p.toJson());
    }
    for (var i = 1; i < points.length; i++) {
      cumulative.add(cumulative.last + points[i - 1].metersTo(points[i]));
    }
    if (cumulative.last <= 0) {
      throw const FormatException('Маршрут має нульову довжину.');
    }
    for (var i = 1; i < points.length - 1; i++) {
      if (points[i - 1].metersTo(points[i]) < 2 ||
          points[i].metersTo(points[i + 1]) < 2) {
        continue;
      }
      final turn =
          (_bearing(points[i], points[i + 1]) -
                  _bearing(points[i - 1], points[i]) +
                  540) %
              360 -
          180;
      if (turn.abs() < 45 ||
          (_turns.isNotEmpty && cumulative[i] - _turns.last.$1 < 15)) {
        continue;
      }
      _turns.add((
        cumulative[i],
        turn.abs() > 150
            ? 'Розворот'
            : turn > 0
            ? 'Праворуч'
            : 'Ліворуч',
      ));
    }
  }
  final List<RoutePoint> points;
  final cumulative = <double>[0];
  final _turns = <(double, String)>[];
  double _progress = 0;
  DateTime? _acceptedAt, _lastFix;
  double get meters => cumulative.last;

  RouteReading update(RouteFix fix, {DateTime? now}) {
    final current = now ?? DateTime.now();
    if (current.difference(fix.time) > const Duration(seconds: 15) ||
        fix.time.difference(current) > const Duration(seconds: 3) ||
        (_lastFix != null && !fix.time.isAfter(_lastFix!))) {
      return RouteReading(GuideStatus.stale, meters - _progress, 0);
    }
    _lastFix = fix.time;
    if (!fix.accuracy.isFinite ||
        fix.accuracy < 0 ||
        fix.accuracy > 75 ||
        !fix.point.latitude.isFinite ||
        !fix.point.longitude.isFinite ||
        fix.point.latitude.abs() > 90 ||
        fix.point.longitude.abs() > 180) {
      return RouteReading(GuideStatus.inaccurate, meters - _progress, 0);
    }
    var distance = double.infinity, along = 0.0;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      final cos = math
          .cos(fix.point.latitude * math.pi / 180)
          .abs()
          .clamp(.000001, 1);
      final dx = (b.longitude - a.longitude) * cos,
          dy = b.latitude - a.latitude;
      final denominator = dx * dx + dy * dy;
      if (denominator == 0) continue;
      final fraction =
          (((fix.point.longitude - a.longitude) * cos * dx +
                      (fix.point.latitude - a.latitude) * dy) /
                  denominator)
              .clamp(0.0, 1.0);
      final projected = RoutePoint(
        a.latitude + fraction * (b.latitude - a.latitude),
        a.longitude + fraction * (b.longitude - a.longitude),
      );
      final d = fix.point.metersTo(projected);
      final position =
          cumulative[i - 1] + fraction * (cumulative[i] - cumulative[i - 1]);
      if (d < distance - 1 ||
          (d <= distance + 1 &&
              _acceptedAt != null &&
              (position - _progress).abs() < (along - _progress).abs())) {
        distance = d;
        along = position;
      }
    }
    if (distance > math.max(30, fix.accuracy * 1.5)) {
      return RouteReading(GuideStatus.offRoute, meters - _progress, distance);
    }
    if (_acceptedAt != null &&
        (along - _progress).abs() >
            math.max(
              60,
              fix.time.difference(_acceptedAt!).inMilliseconds / 1000 * 4 + 20,
            )) {
      return RouteReading(GuideStatus.inaccurate, meters - _progress, distance);
    }
    _progress = along.clamp(0, meters);
    _acceptedAt = fix.time;
    final remaining = meters - _progress;
    final arrived =
        remaining <= 15 &&
        fix.accuracy <= 20 &&
        fix.point.metersTo(points.last) <= 15;
    final turn = _turns.where((t) => t.$1 > _progress + 4).firstOrNull;
    return RouteReading(
      arrived ? GuideStatus.arrived : GuideStatus.following,
      remaining,
      distance,
      turn: turn?.$2,
      toTurn: turn == null ? null : turn.$1 - _progress,
    );
  }
}

double _bearing(RoutePoint a, RoutePoint b) {
  final lat1 = a.latitude * math.pi / 180, lat2 = b.latitude * math.pi / 180;
  final longitude = (b.longitude - a.longitude) * math.pi / 180;
  return math.atan2(
        math.sin(longitude) * math.cos(lat2),
        math.cos(lat1) * math.sin(lat2) -
            math.sin(lat1) * math.cos(lat2) * math.cos(longitude),
      ) *
      180 /
      math.pi;
}
