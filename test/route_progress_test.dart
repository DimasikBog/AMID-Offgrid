import 'dart:async';

import 'package:amid_offgrid/models/route_network.dart';
import 'package:amid_offgrid/models/route_progress.dart';
import 'package:amid_offgrid/services/map_lookup.dart';
import 'package:amid_offgrid/widgets/route_guide_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final epoch = DateTime.utc(2026, 11, 30, 12);
  RouteFix fix(double lat, double lon, {double accuracy = 5, int second = 0}) =>
      RouteFix(
        RoutePoint(lat, lon),
        accuracy,
        epoch.add(Duration(seconds: second)),
      );
  test(
    'fresh fixes track distance, the next left turn, and accurate arrival',
    () {
      final route = RouteProgress(const [
        RoutePoint(50, 15),
        RoutePoint(50, 15.002),
        RoutePoint(50.002, 15.002),
      ]);
      final first = route.update(fix(50, 15.0001), now: epoch);
      expect(first.status, GuideStatus.following);
      expect(first.turn, 'Ліворуч');
      final next = route.update(
        fix(50, 15.0008, second: 20),
        now: epoch.add(const Duration(seconds: 20)),
      );
      expect(next.remaining, lessThan(first.remaining));
      final near = route.update(
        fix(50.00195, 15.002, accuracy: 30, second: 120),
        now: epoch.add(const Duration(seconds: 120)),
      );
      expect(near.status, GuideStatus.following);
      final arrived = route.update(
        fix(50.00198, 15.002, second: 121),
        now: epoch.add(const Duration(seconds: 121)),
      );
      expect(arrived.status, GuideStatus.arrived);
    },
  );
  test('stale, future, inaccurate and impossible jump fixes cannot declare arrival', () {
    final route = RouteProgress(const [
      RoutePoint(50, 15),
      RoutePoint(50, 15.01),
    ]);
    final first = route.update(fix(50, 15), now: epoch);
    expect(
      route
          .update(
            fix(50, 15.01, second: 1),
            now: epoch.add(const Duration(seconds: 1)),
          )
          .status,
      GuideStatus.inaccurate,
    );
    expect(
      route
          .update(
            fix(50, 15.01, accuracy: 200, second: 2),
            now: epoch.add(const Duration(seconds: 2)),
          )
          .status,
      GuideStatus.inaccurate,
    );
    expect(
      route
          .update(
            fix(50, 15.01, second: 3),
            now: epoch.add(const Duration(seconds: 30)),
          )
          .status,
      GuideStatus.stale,
    );
    expect(
      route.update(fix(50, 15.01, second: 60), now: epoch).status,
      GuideStatus.stale,
    );
    final off = route.update(
      fix(50.003, 15.001, second: 31),
      now: epoch.add(const Duration(seconds: 31)),
    );
    expect(off.status, GuideStatus.offRoute);
    expect(off.remaining, first.remaining);
  });
  test('a loop start is not confused with its coincident finish', () {
    final route = RouteProgress(const [
      RoutePoint(50, 15),
      RoutePoint(50, 15.001),
      RoutePoint(50.001, 15.001),
      RoutePoint(50.001, 15),
      RoutePoint(50, 15),
    ]);
    final start = route.update(fix(50, 15), now: epoch);
    expect(start.status, GuideStatus.following);
    expect(start.remaining, greaterThan(300));
    expect(
      () => RouteProgress(const [RoutePoint(0, 0), RoutePoint(0, 0)]),
      throwsFormatException,
    );
  });
  for (final background in [true, false]) {
    testWidgets(
      background
          ? 'GPS stops in the background and does not restart itself'
          : 'GPS stops when the map tab becomes inactive',
      (tester) async {
        var requested = 0, cancelled = false, positions = 0;
        final controller = StreamController<RouteFix>(
          onCancel: () {
            cancelled = true;
          },
        );
        const from = MapPlace('A', RoutePoint(50, 15)),
            to = MapPlace('B', RoutePoint(50, 15.002));
        const route = RoadDirections(
          from,
          to,
          'foot',
          [RoutePoint(50, 15), RoutePoint(50, 15.002)],
          143,
          114,
          offline: true,
        );
        Widget page(bool active) => MaterialApp(
          home: Scaffold(
            body: RouteGuidePanel(
              route: route,
              active: active,
              onFix: (_) => positions++,
              stream: () {
                requested++;
                return controller.stream;
              },
            ),
          ),
        );
        await tester.pumpWidget(page(true));
        expect(requested, 0);
        await tester.tap(find.text('Почати GPS-супровід'));
        await tester.pump();
        expect(requested, 1);
        controller.add(
          RouteFix(const RoutePoint(50, 15.0004), 5, DateTime.now()),
        );
        await tester.pump();
        expect(positions, 1);
        expect(find.textContaining('Залишилося'), findsOneWidget);
        if (background) {
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.hidden,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pump();
        } else {
          await tester.pumpWidget(page(false));
        }
        expect(cancelled, isTrue);
        expect(find.text('Почати GPS-супровід'), findsOneWidget);
        expect(requested, 1);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        controller.close().ignore();
        await tester.pump();
      },
    );
  }
}
