// Explicit public-data acceptance: never part of deterministic unit checks.
import 'dart:io';
import 'dart:convert';

import 'package:amid_offgrid/models/route_network.dart';
import 'package:amid_offgrid/models/data.dart';
import 'package:amid_offgrid/models/street_map.dart';
import 'package:amid_offgrid/models/walking_network.dart';
import 'package:amid_offgrid/services/walking_download.dart';
import 'package:amid_offgrid/services/route_worker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'real OSM area produces a routable persisted pedestrian graph',
    () async {
      final f = await openTestStore();
      final worker = RouteWorker();
      final failures = <String>[];
      try {
        for (final source in walkingEndpoints.entries) {
          final download = WalkingDownload(
            clientFactory: () => HttpOverrides.runWithHttpOverrides(
              http.Client.new,
              _LiveHttp(),
            ),
          );
          try {
            final pack = await download.download(
              StreetBounds(15.199, 50.0275, 15.202, 50.029),
              'OSM Kolín acceptance',
              endpoint: source.value,
            );
            await f.store.importKnowledge(pack);
            final n = RouteNetwork.parse(pack['routing']);
            final edge = n.edges.firstWhere((e) => e.meters > 5);
            final from = n.nodes[edge.from]!, to = n.nodes[edge.to]!;
            final result = await worker.calculate({
              'network': pack['routing'],
              'fromCoordinate': from.point.toJson(),
              'toCoordinate': to.point.toJson(),
            });
            expect(result.meters, closeTo(edge.meters, .01));
            final evidence = Directory(
              Platform.environment['AMID_WALKING_EVIDENCE'] ??
                  '${Directory.systemTemp.path}/amid-walking-evidence',
            );
            await evidence.create(recursive: true);
            final portable = {
              'format': 'AMID_OFFGRID_PACK',
              'version': 1,
              ...pack,
              'articles': [
                for (final article in pack['articles'] as List)
                  {
                    'id': (article['key'] as String).substring(
                      (pack['id'] as String).length + 2,
                    ),
                    'title': article['title'],
                    'body': article['body'],
                    'category': article['category'],
                    'source': article['source'],
                  },
              ],
            };
            expect(parsePack(portable)['routing']['profile'], 'foot');
            await File('${evidence.path}/network.json')
                .writeAsString(jsonEncode(portable));
            await File('${evidence.path}/result.json').writeAsString(
              jsonEncode({
                'source': source.value,
                'nodes': n.nodes.length,
                'edges': n.edges.length,
                'from': from.id,
                'to': to.id,
                'route_meters': result.meters,
                'direct_edge_meters': edge.meters,
                'earlier_source_errors': failures,
              }),
            );
            debugPrint(
              'OSM_LIVE_WALKING_OK ${source.key}: ${n.nodes.length} nodes, ${n.edges.length} edges, ${result.meters} m',
            );
            return;
          } catch (e) {
            failures.add('${source.key}: $e');
            debugPrint(failures.last);
          } finally {
            download.dispose();
          }
        }
        fail(
          'No live source accepted the bounded OSM query: ${failures.join('; ')}',
        );
      } finally {
        worker.dispose();
        await f.store.close();
        await f.root.delete(recursive: true);
      }
    },
    skip: Platform.environment['AMID_LIVE_WALKING'] != '1',
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

class _LiveHttp extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)
        ..findProxy = HttpClient.findProxyFromEnvironment;
}
