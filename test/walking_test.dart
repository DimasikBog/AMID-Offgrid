import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:amid_offgrid/services/backend_native.dart';
import 'package:amid_offgrid/services/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:amid_offgrid/models/data.dart';
import 'package:amid_offgrid/models/route_network.dart';
import 'package:amid_offgrid/models/street_map.dart';
import 'package:amid_offgrid/models/walking_network.dart';
import 'package:amid_offgrid/services/backup_codec.dart';
import 'package:amid_offgrid/services/map_lookup.dart';
import 'package:amid_offgrid/services/walking_download.dart';
import 'package:amid_offgrid/services/route_worker.dart';
import 'package:amid_offgrid/services/document_codec.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

Json osm({Map<String, String>? tags, Map<String, String>? middleTags}) => {
  'elements': [
    {'type': 'node', 'id': 1, 'lat': 50, 'lon': 15},
    {'type': 'node', 'id': 2, 'lat': 50, 'lon': 15.001, 'tags': ?middleTags},
    {'type': 'node', 'id': 3, 'lat': 50, 'lon': 15.002},
    {'type': 'node', 'id': 4, 'lat': 50.001, 'lon': 15.001},
    {
      'type': 'way',
      'id': 10,
      'nodes': [1, 2, 3],
      'tags': tags ?? {'highway': 'residential', 'name': 'Вулиця Миру'},
    },
    {
      'type': 'way',
      'id': 20,
      'nodes': [2, 4],
      'tags': {'highway': 'footway', 'name': 'Стежка парку'},
    },
  ],
};
RouteNetwork network(Json data) =>
    RouteNetwork.parse(walkingPack(data, 'walking-test', 'Шляхи')['routing']);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('real Kolin OSM JSON imports offline and matches independent road distances', () async {
    final bytes = File('test/fixtures/kolin_walking_osm.json')
        .readAsBytesSync();
    final pack = documentPack(
      decodeDocument('Kolin OSM.json', bytes),
      'Kolin OSM',
    );
    final worker = RouteWorker();
    try {
      final result = await worker.calculate({
        'network': pack['routing'],
        'fromCoordinate': [15.1993724, 50.0282159],
        'toCoordinate': [15.2005414, 50.0279765],
      });
      expect(result.meters, closeTo(87.65196179702005, .01));
      expect(result.points, hasLength(6));
      expect(result.legs.every((l) => l.edge.name == 'Pražská'), isTrue);
      expect(pack['license'], contains('ODbL'));
      expect(pack['routing']['profile'], 'foot');
      final example = parsePack(
        decodeObject(File('examples/kolin_walking.json').readAsStringSync()),
      );
      expect(example['routing']['profile'], 'foot');
      expect(example['articles'], hasLength(1));
    } finally {
      worker.dispose();
    }
  });
  test(
    'OSM IDs define junctions, names survive canonical profile roundtrip',
    () {
      final n = network(osm());
      final route = n.shortestPath('osm-1', 'osm-4');
      expect(route.nodes.map((n) => n.id), ['osm-1', 'osm-2', 'osm-4']);
      expect(route.legs.map((l) => l.edge.name), [
        'Вулиця Миру',
        'Стежка парку',
      ]);
      expect(n.profile, 'foot');
      expect(RouteNetwork.parse(n.toJson()).toJson(), n.toJson());
    },
  );
  test('pedestrian one-way applies; ordinary vehicle one-way does not', () {
    final normal = network(
      osm(tags: {'highway': 'residential', 'oneway': 'yes'}),
    );
    expect(normal.shortestPath('osm-3', 'osm-1').legs, hasLength(2));
    final single = network(
      osm(tags: {'highway': 'footway', 'oneway:foot': 'yes'}),
    );
    expect(() => single.shortestPath('osm-3', 'osm-1'), throwsFormatException);
    expect(single.shortestPath('osm-1', 'osm-3').legs, hasLength(2));
    final reversed = network(
      osm(tags: {'highway': 'footway', 'oneway:foot': '-1'}),
    );
    expect(reversed.shortestPath('osm-3', 'osm-1').legs, hasLength(2));
  });
  test('private, closed, conditional and unsupported ways never become usable edges', () {
    for (final tags in [
      {'highway': 'residential', 'access': 'private'},
      {'highway': 'footway', 'foot': 'no'},
      {'highway': 'motorway', 'foot': 'yes'},
      {'highway': 'construction'},
      {'highway': 'path', 'foot:conditional': 'no @ (sunset-sunrise)'},
      {'highway': 'path', 'oneway:foot:conditional': 'yes @ (Mo-Fr)'},
      {'highway': 'path', 'sac_scale': 'demanding_mountain_hiking'},
      {'highway': 'path', 'ford': 'yes'},
      {'highway': 'cycleway'},
    ]) {
      final n = network(osm(tags: tags));
      expect(
        n.edges.every((e) => e.id.startsWith('osm-20-')),
        isTrue,
        reason: '$tags',
      );
    }
    final override = network(
      osm(tags: {'highway': 'footway', 'access': 'no', 'foot': 'yes'}),
    );
    expect(override.shortestPath('osm-1', 'osm-3').legs, hasLength(2));
  });
  test(
    'barriers and explicit foot restrictions do not silently join paths',
    () {
      expect(
        () => network(osm(middleTags: {'barrier': 'gate'})),
        throwsFormatException,
      );
      final data = osm();
      (data['elements'] as List).add({
        'type': 'relation',
        'id': 50,
        'tags': {'type': 'restriction', 'restriction:foot': 'no_left_turn'},
        'members': [
          {'type': 'way', 'ref': 10, 'role': 'from'},
        ],
      });
      expect(
        network(data).edges.every((e) => e.id.startsWith('osm-20-')),
        isTrue,
      );
    },
  );
  test('incomplete, duplicated and error responses fail without partial activation', () {
    for (final mutation in <void Function(Json)>[
      (d) => d['remark'] = 'runtime timeout',
      (d) => (d['elements'] as List).removeAt(0),
      (d) => (d['elements'] as List).add(d['elements'][0]),
      (d) => d['elements'][4]['tags'] = {'highway': 42},
    ]) {
      final data = osm();
      mutation(data);
      expect(() => network(data), throwsFormatException);
    }
    expect(
      () => walkingQuery(StreetBounds(-180, -85, 180, 85)),
      throwsFormatException,
    );
    expect(
      () => walkingQuery(StreetBounds(179.99, 0, -179.99, .001)),
      throwsFormatException,
    );
    expect(
      walkingQuery(StreetBounds(15, 50, 15.001, 50.001)),
      contains('node(w.roads)'),
    );
  });
  test('coordinate snaps split a real edge, preserve direction and exact partial distance', () {
    final n = network(osm());
    const a = RoutePoint(50, 15.0002), b = RoutePoint(50, 15.0008);
    for (final pair in [(a, b), (b, a)]) {
      final result = n.betweenCoordinates(pair.$1, pair.$2);
      expect(result.points.first.longitude, closeTo(pair.$1.longitude, 1e-9));
      expect(result.points.last.longitude, closeTo(pair.$2.longitude, 1e-9));
      expect(result.meters, closeTo(a.metersTo(b), .01));
    }
    final one = network(
      osm(tags: {'highway': 'footway', 'oneway:foot': 'yes'}),
    );
    expect(() => one.betweenCoordinates(b, a), throwsFormatException);
    expect(() => n.betweenCoordinates(a, a), throwsFormatException);
    expect(
      () => n.betweenCoordinates(const RoutePoint(0, 0), b),
      throwsFormatException,
    );
  });
  test('edge snapping preserves curved geometry and never connects a bridge crossing', () {
    final n = RouteNetwork.parse({
      'format': 'AMID_ROUTE_NETWORK',
      'version': 1,
      'synthetic': false,
      'nodes': [
        {
          'id': 'a',
          'name': 'A',
          'coordinate': [0, 0],
        },
        {
          'id': 'b',
          'name': 'B',
          'coordinate': [.002, 0],
        },
      ],
      'edges': [
        {
          'id': 'split-0',
          'from': 'a',
          'to': 'b',
          'name': 'Curve',
          'bidirectional': true,
          'via': [
            [.001, .001],
          ],
        },
      ],
    });
    final result = n.betweenCoordinates(
      const RoutePoint(.0002, .0002),
      const RoutePoint(.0002, .0018),
    );
    expect(result.points, hasLength(3));
    expect(result.points[1].latitude, .001);
    final bridge = RouteNetwork.parse({
      'format': 'AMID_ROUTE_NETWORK',
      'version': 1,
      'synthetic': false,
      'nodes': [
        {
          'id': 'a',
          'name': 'A',
          'coordinate': [-.001, 0],
        },
        {
          'id': 'b',
          'name': 'B',
          'coordinate': [.001, 0],
        },
        {
          'id': 'c',
          'name': 'C',
          'coordinate': [0, -.001],
        },
        {
          'id': 'd',
          'name': 'D',
          'coordinate': [0, .001],
        },
      ],
      'edges': [
        {
          'id': 'bridge',
          'from': 'a',
          'to': 'b',
          'name': 'Bridge',
          'bidirectional': true,
        },
        {
          'id': 'under',
          'from': 'c',
          'to': 'd',
          'name': 'Under',
          'bidirectional': true,
        },
      ],
    });
    expect(
      () => bridge.betweenCoordinates(
        const RoutePoint(0, -.0008),
        const RoutePoint(.0008, 0),
      ),
      throwsFormatException,
    );
  });
  test('walking network survives SQLite and backup; street names search without HTTP', () async {
    final f = await openTestStore();
    var store = f.store;
    try {
      await f.store.importKnowledge(walkingPack(osm(), 'walk-data', 'Парк'));
      expect(localMapPlaces(f.store, 'миру').single.name, 'Вулиця Миру');
      final backup = store.backup();
      await store.close();
      store = await AppStore.open(
        backend: await PlatformBackend.open(
          factory: databaseFactoryFfi,
          root: f.root,
        ),
        seedText: File('assets/starter.json').readAsStringSync(),
      );
      expect(localMapPlaces(store, 'миру'), hasLength(1));
      expect(backup['packs'].single['routing']['profile'], 'foot');
      await store.removePack('walk-data');
      expect(localMapPlaces(store, 'миру'), isEmpty);
      await store.restore(backup);
      expect(localMapPlaces(store, 'миру'), hasLength(1));
    } finally {
      await store.close();
      await f.root.delete(recursive: true);
    }
  });
  test('prepared geometry stays inside its area; conditional directions and fords are excluded', () {
    final pack = walkingPack(
      osm(),
      'bounded',
      'Bounded',
      bounds: StreetBounds(15, 50, 15.0011, 50.0011),
    );
    final n = RouteNetwork.parse(pack['routing']);
    expect(n.nodes.containsKey('osm-3'), isFalse);
    for (final tags in [
      {'highway': 'footway', 'foot:forward:conditional': 'no @ (Mo-Fr)'},
      {'highway': 'path', 'oneway': 'yes'},
      {'highway': 'path', 'ford': 'stepping_stones'},
    ]) {
      expect(
        network(osm(tags: tags)).edges.every((e) => e.id.startsWith('osm-20-')),
        isTrue,
      );
    }
  });
  test('a response arriving after cancellation is subscribed and closed immediately', () async {
    final response = Completer<http.StreamedResponse>();
    var cancelled = false;
    final body = StreamController<List<int>>(
      onCancel: () {
        cancelled = true;
      },
    );
    final download = WalkingDownload(
      clientFactory: () => _HeaderClient(response.future),
    );
    final operation = download.download(
      StreetBounds(15, 50, 15.001, 50.001),
      'Late',
    );
    final expected = expectLater(operation, throwsA(isA<OperationCancelled>()));
    download.cancel();
    await expected;
    response.complete(http.StreamedResponse(body.stream, 200));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(cancelled, isTrue);
    download.dispose();
    await body.close();
  });
  test(
    'untrusted servers and oversized areas never create an HTTP client',
    () async {
      var created = false;
      final download = WalkingDownload(
        clientFactory: () {
          created = true;
          throw StateError('must not connect');
        },
      );
      await expectLater(
        download.download(
          StreetBounds(15, 50, 15.001, 50.001),
          'A',
          endpoint: 'http://127.0.0.1/',
        ),
        throwsFormatException,
      );
      await expectLater(
        download.download(StreetBounds(-180, -85, 180, 85), 'B'),
        throwsFormatException,
      );
      expect(created, isFalse);
      download.dispose();
    },
  );
  test(
    'regional source is preserved and an HTTP error never switches operator',
    () async {
      var requests = 0;
      final download = WalkingDownload(
        clientFactory: () => MockClient((request) async {
          requests++;
          expect(request.url.toString(), walkingEuropeEndpoint);
          return requests == 1
              ? http.Response('temporarily unavailable', 503)
              : http.Response(
                  jsonEncode(osm()),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
        }),
      );
      try {
        final bounds = StreetBounds(15, 50, 15.001, 50.001);
        await expectLater(
          download.download(bounds, 'Район', endpoint: walkingEuropeEndpoint),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'HTTP status',
              contains('HTTP 503'),
            ),
          ),
        );
        expect(requests, 1);
        final pack = await download.download(
          bounds,
          'Район',
          endpoint: walkingEuropeEndpoint,
        );
        expect(pack['articles'].single['source'], walkingEuropeEndpoint);
        expect(requests, 2);
      } finally {
        download.dispose();
      }
    },
  );
  test(
    'explicit download is bounded and emits a canonical offline pack',
    () async {
      var requests = 0;
      final download = WalkingDownload(
        clientFactory: () => MockClient((request) async {
          requests++;
          expect(request.method, 'POST');
          expect(request.url.toString(), walkingEndpoint);
          expect(
            Uri.splitQueryString(request.body)['data'],
            contains('way[highway]'),
          );
          return http.Response(
            jsonEncode(osm()),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      try {
        final pack = await download.download(
          StreetBounds(15, 50, 15.001, 50.001),
          'Шляхи',
        );
        expect(pack['routing']['profile'], 'foot');
        expect(requests, 1);
      } finally {
        download.dispose();
      }
    },
  );
  test(
    'cancel and total deadline close a body stalled without new chunks',
    () async {
      for (final cancel in [true, false]) {
        var stopped = false;
        final body = StreamController<List<int>>(
          onCancel: () {
            stopped = true;
          },
        );
        final client = _StreamClient(body.stream);
        final downloader = WalkingDownload(
          clientFactory: () => client,
          timeout: const Duration(milliseconds: 70),
        );
        final result = downloader.download(
          StreetBounds(15, 50, 15.001, 50.001),
          'Paths',
        );
        final expected = expectLater(
          result,
          throwsA(cancel ? isA<OperationCancelled>() : isA<TimeoutException>()),
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
        if (cancel) downloader.cancel();
        await expected;
        await Future<void>.delayed(Duration.zero);
        expect(stopped, isTrue);
        expect(client.closed, isTrue);
        downloader.dispose();
        await body.close();
      }
    },
  );
}

class _StreamClient extends http.BaseClient {
  _StreamClient(this.stream);
  final Stream<List<int>> stream;
  bool closed = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(stream, 200);
  @override
  void close() {
    closed = true;
  }
}

class _HeaderClient extends http.BaseClient {
  _HeaderClient(this.response);
  final Future<http.StreamedResponse> response;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => response;
  @override
  void close() {}
}
