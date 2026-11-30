import 'data.dart';
import 'route_network.dart';
import 'street_map.dart';

const walkingEndpoint = 'https://overpass-api.de/api/interpreter';
const walkingEuropeEndpoint = 'https://ovp.dresel.systems/api/interpreter';
const walkingEndpoints = {
  'FOSSGIS': walkingEndpoint,
  'Private.coffee': 'https://overpass.private.coffee/api/interpreter',
  'dresel.systems · Європа': walkingEuropeEndpoint,
};
const walkingLicense =
    '© OpenStreetMap contributors · ODbL 1.0 · https://www.openstreetmap.org/copyright';
const maxWalkingResponse = 8 * 1024 * 1024;

String walkingQuery(StreetBounds bounds) {
  final width = RoutePoint(
    bounds.centerLatitude,
    bounds.west,
  ).metersTo(RoutePoint(bounds.centerLatitude, bounds.east));
  final height = RoutePoint(
    bounds.south,
    bounds.centerLongitude,
  ).metersTo(RoutePoint(bounds.north, bounds.centerLongitude));
  if (bounds.west >= bounds.east ||
      width > 10000 ||
      height > 10000 ||
      width * height > 25000000) {
    throw const FormatException(
      'Наблизь карту: пішохідна область має бути до 25 км², без переходу через антимеридіан.',
    );
  }
  final bbox = '${bounds.south},${bounds.west},${bounds.north},${bounds.east}';
  // Include pedestrian restriction relations and every referenced node.
  return '[out:json][timeout:25][maxsize:33554432];'
      'way[highway]($bbox)->.roads;'
      '(.roads;node(w.roads);rel(bw.roads)[type=restriction];);out body;';
}

/// Bounded entry point for compute(): decode/convert off the native UI thread.
Json decodeWalkingPack(Json input) {
  final text = input['text'] as String;
  if (text.length > maxWalkingResponse) {
    throw const FormatException('Мережа завелика.');
  }
  return walkingPack(
    decodeObject(text),
    input['id'] as String,
    input['title'] as String,
    endpoint: input['endpoint'] as String?,
    bounds: input['bounds'] == null
        ? null
        : StreetBounds(
            input['bounds'][0] as double,
            input['bounds'][1] as double,
            input['bounds'][2] as double,
            input['bounds'][3] as double,
          ),
  );
}

Json walkingPack(
  Json data,
  String id,
  String title, {
  StreetBounds? bounds,
  String? endpoint,
}) {
  if (endpoint != null && !walkingEndpoints.values.contains(endpoint)) {
    throw const FormatException('Невідоме джерело шляхів.');
  }
  final elements = data['elements'];
  if (data.containsKey('remark') ||
      elements is! List ||
      elements.length > 60000) {
    throw const FormatException(
      'Джерело не повернуло повну мережу. Наблизь карту й повтори.',
    );
  }
  final rawNodes = <int, Json>{}, ways = <int, Json>{}, blockedWays = <int>{};
  for (final raw in elements) {
    final element = checkedObject(raw, 'об’єкт OSM'), key = element['id'];
    if (key is! int || key <= 0 || key > 9007199254740991) {
      throw const FormatException('Некоректний ID OSM.');
    }
    final tags = _tags(element);
    if (element['type'] == 'node') {
      if (rawNodes.containsKey(key)) {
        throw const FormatException('Повтор вузла OSM.');
      }
      RoutePoint.parse([element['lon'], element['lat']]);
      rawNodes[key] = element;
    } else if (element['type'] == 'way') {
      if (ways.containsKey(key)) {
        throw const FormatException('Повтор шляху OSM.');
      }
      ways[key] = element;
    } else if (element['type'] == 'relation' &&
        (tags.containsKey('restriction:foot') ||
            tags.containsKey('restriction:foot:conditional'))) {
      final members = element['members'];
      if (members is! List) {
        throw const FormatException('Некоректне обмеження OSM.');
      }
      for (final member in members) {
        final m = checkedObject(member, 'учасник обмеження');
        if (m['type'] == 'way' && m['ref'] is int) {
          blockedWays.add(m['ref'] as int);
        }
      }
    }
  }
  final nodes = <int, Json>{}, edges = <Json>[];
  for (final entry in ways.entries) {
    final way = entry.value, tags = _tags(way), refs = way['nodes'];
    if (!_walkable(tags) || blockedWays.contains(entry.key)) continue;
    if (refs is! List ||
        refs.length < 2 ||
        refs.length > 20000 ||
        refs.any((r) => r is! int || !rawNodes.containsKey(r))) {
      throw const FormatException(
        'У мережі бракує вузлів. Неповний шлях не буде з’єднано.',
      );
    }
    final name = boundedText(
      tags['name'] ?? tags['ref'] ?? _roadName(tags['highway']!),
      150,
    );
    for (var i = 1; i < refs.length; i++) {
      final a = refs[i - 1] as int, b = refs[i] as int;
      if (a == b ||
          !_nodePassable(_tags(rawNodes[a]!)) ||
          !_nodePassable(_tags(rawNodes[b]!))) {
        continue;
      }
      final pa = RoutePoint.parse([rawNodes[a]!['lon'], rawNodes[a]!['lat']]);
      final pb = RoutePoint.parse([rawNodes[b]!['lon'], rawNodes[b]!['lat']]);
      if (bounds != null &&
          [pa, pb].any(
            (p) =>
                p.longitude < bounds.west ||
                p.longitude > bounds.east ||
                p.latitude < bounds.south ||
                p.latitude > bounds.north,
          )) {
        continue;
      }
      if (pa.metersTo(pb) < .01) continue;
      for (final n in [a, b]) {
        nodes.putIfAbsent(
          n,
          () => {
            'id': 'osm-$n',
            'name': boundedText(
              _tags(rawNodes[n]!)['name'] ?? '$name · $n',
              150,
            ),
            'coordinate': [rawNodes[n]!['lon'], rawNodes[n]!['lat']],
          },
        );
      }
      final reverse = tags['oneway:foot'] == '-1';
      edges.add({
        'id': 'osm-${entry.key}-$i',
        'from': 'osm-${reverse ? b : a}',
        'to': 'osm-${reverse ? a : b}',
        'name': name,
        'bidirectional': !{
          'yes',
          '1',
          'true',
          '-1',
        }.contains(tags['oneway:foot']),
      });
      if (nodes.length > RouteNetwork.maxNodes ||
          edges.length > RouteNetwork.maxEdges) {
        throw const FormatException(
          'У цій області забагато шляхів. Наблизь карту й підготуй меншу область.',
        );
      }
    }
  }
  return parsePack({
    'format': 'AMID_OFFGRID_PACK',
    'version': 1,
    'id': id,
    'title': title,
    'license': walkingLicense,
    'articles': <Json>[
      {
        'id': 'walking-source',
        'title': 'Про пішохідну мережу · $title',
        'category': 'Карти',
        'source': endpoint ?? 'https://www.openstreetmap.org/copyright',
        'body':
            '$walkingLicense\nЗнімок OSM: ${data['osm3s'] is Map && data['osm3s']['timestamp_osm_base'] is String ? boundedText(data['osm3s']['timestamp_osm_base'] as String, 100) : 'дату не надано'}.\nПішохідні дороги й стежки; умовні, приватні та непідтримувані проходи пропущені. Нові розрахунки виконуються на пристрої. Стан доріг і місцеві правила потребують перевірки на місці.',
      },
    ],
    'routing': {
      'format': 'AMID_ROUTE_NETWORK',
      'version': 1,
      'synthetic': false,
      'profile': 'foot',
      'nodes': nodes.values.toList(),
      'edges': edges,
    },
  });
}

Map<String, String> _tags(Json element) {
  final raw = element['tags'];
  if (raw == null) return {};
  if (raw is! Map ||
      raw.length > 200 ||
      raw.entries.any((e) => e.key is! String || e.value is! String)) {
    throw const FormatException('Некоректні теги OSM.');
  }
  return Map<String, String>.from(raw);
}

bool _access(Map<String, String> tags) {
  if (tags.keys.any(
    (k) =>
        k.endsWith(':conditional') &&
        (k.startsWith('foot:') ||
            k.startsWith('access:') ||
            k.startsWith('oneway:foot:')),
  )) {
    return false;
  }
  final access = tags['foot'] ?? tags['access'];
  return access == null ||
      {'yes', 'designated', 'permissive', 'official'}.contains(access);
}

bool _walkable(Map<String, String> t) {
  if (!_access(t) ||
      t.containsKey('oneway:foot:conditional') ||
      t.containsKey('foot:forward') ||
      t.containsKey('foot:backward') ||
      t.containsKey('access:forward') ||
      t.containsKey('access:backward') ||
      t.containsKey('opening_hours') ||
      t['indoor'] == 'yes' ||
      (t['ford'] != null && t['ford'] != 'no') ||
      t['area'] == 'yes' ||
      (t['sac_scale'] != null && t['sac_scale'] != 'hiking') ||
      {'no', 'horrible'}.contains(t['trail_visibility']) ||
      (t['oneway:foot'] != null &&
          !{
            'yes',
            '1',
            'true',
            '-1',
            'no',
            '0',
            'false',
          }.contains(t['oneway:foot']))) {
    return false;
  }
  if ({'footway', 'pedestrian', 'path', 'steps'}.contains(t['highway']) &&
      t['oneway:foot'] == null &&
      {'yes', '1', 'true', '-1'}.contains(t['oneway'])) {
    return false;
  }
  const ordinary = {
    'residential',
    'living_street',
    'service',
    'unclassified',
    'tertiary',
    'tertiary_link',
    'secondary',
    'secondary_link',
    'primary',
    'primary_link',
    'footway',
    'pedestrian',
    'path',
    'track',
    'steps',
  };
  if (ordinary.contains(t['highway'])) return true;
  return {
        'cycleway',
        'bridleway',
        'trunk',
        'trunk_link',
      }.contains(t['highway']) &&
      {'yes', 'designated', 'permissive', 'official'}.contains(t['foot']);
}

bool _nodePassable(Map<String, String> tags) {
  if (!_access(tags) ||
      tags.containsKey('opening_hours') ||
      tags['locked'] == 'yes' ||
      tags['highway'] == 'ford' ||
      (tags['ford'] != null && tags['ford'] != 'no')) {
    return false;
  }
  final barrier = tags['barrier'];
  return barrier == null ||
      {'entrance', 'kerb', 'bollard', 'cycle_barrier'}.contains(barrier) ||
      {'yes', 'designated', 'permissive', 'official'}.contains(tags['foot']);
}

String _roadName(String highway) => switch (highway) {
  'steps' => 'Сходи',
  'path' => 'Стежка',
  'track' => 'Ґрунтова дорога',
  'footway' || 'pedestrian' => 'Пішохідний шлях',
  _ => 'Вулиця',
};
