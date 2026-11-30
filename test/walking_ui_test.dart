import 'dart:async';

import 'package:amid_offgrid/models/route_network.dart';
import 'package:amid_offgrid/models/street_map.dart';
import 'package:amid_offgrid/models/walking_network.dart';
import 'package:amid_offgrid/screens/road_directions_screen.dart';
import 'package:amid_offgrid/screens/walking_download_screen.dart';
import 'package:amid_offgrid/services/map_lookup.dart';
import 'package:amid_offgrid/services/walking_download.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'support.dart';
import 'walking_test.dart' as fixture;

Widget app(Widget screen) => MaterialApp(
  locale: const Locale('uk'),
  supportedLocales: const [Locale('uk')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: screen,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<void> chooseFinish(WidgetTester tester) async {
    await tester.tap(find.text('Обрати фініш'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '50, 15.0018');
    await tester.tap(find.text('На пристрої'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Координати'));
    await tester.pumpAndSettle();
  }

  for (final cancel in [false, true]) {
    testWidgets(
      cancel
          ? 'background cancellation discards a late route'
          : 'offline coordinate route works with no HTTP service',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final f = (await tester.runAsync(openTestStore))!;
        final pack = walkingPack(fixture.osm(), 'walking-ui', 'Мережа парку');
        await tester.runAsync(() => f.store.importKnowledge(pack));
        final pending = Completer<OfflineRoute>();
        await tester.pumpWidget(
          app(
            RoadDirectionsScreen(
              store: f.store,
              offline: true,
              initialFrom: const MapPlace('Старт', RoutePoint(50, 15.0002)),
              calculateOffline: cancel
                  ? (_) => pending.future
                  : calculateOfflineRouteAsync,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await chooseFinish(tester);
        final button = find.widgetWithText(FilledButton, 'Побудувати маршрут');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pump();
        if (cancel) {
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          await tester.pump();
          pending.complete(
            calculateOfflineRoute({
              'network': pack['routing'],
              'fromCoordinate': [15.0002, 50],
              'toCoordinate': [15.0018, 50],
            }),
          );
          await tester.pumpAndSettle();
          expect(find.text('Маршрут готовий'), findsNothing);
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
        } else {
          await tester.pumpAndSettle();
          expect(find.text('Маршрут готовий'), findsOneWidget);
          await tester.scrollUntilVisible(find.text('Показати на карті'), 120);
          expect(find.text('Показати на карті'), findsOneWidget);
          await tester.runAsync(() => f.store.removePack('walking-ui'));
          await tester.pumpAndSettle();
          expect(find.text('Маршрут готовий'), findsNothing);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await f.store.close();
          await f.root.delete(recursive: true);
        });
      },
    );
  }
  testWidgets(
    'background stops network preparation and never imports a partial pack',
    (tester) async {
      final f = (await tester.runAsync(openTestStore))!;
      final input = StreamController<List<int>>();
      final download = WalkingDownload(
        clientFactory: () => _Client(input.stream),
      );
      await tester.pumpWidget(
        app(
          WalkingDownloadScreen(
            store: f.store,
            bounds: StreetBounds(15, 50, 15.001, 50.001),
            download: download,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.text('Підготувати');
      await tester.scrollUntilVisible(
        button,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(button);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      expect(f.store.packs.where((p) => p['routing'] is Map), isEmpty);
      expect(
        find.text('Підготовку скасовано. Можна спробувати знову.'),
        findsOneWidget,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      input.close().ignore();
      await tester.pump();

      await tester.runAsync(() async {
        await f.store.close();
        await f.root.delete(recursive: true);
      });
    },
  );
}

Future<OfflineRoute> calculateOfflineRouteAsync(
  Map<String, dynamic> request,
) async => calculateOfflineRoute(request);

class _Client extends http.BaseClient {
  _Client(this.stream);
  final Stream<List<int>> stream;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(stream, 200);
  @override
  void close() {}
}
