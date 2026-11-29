import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

import '../models/music.dart';

http.Request musicRequest(Uri uri) {
  final request = http.Request('GET', uri)..followRedirects = false;
  if (!kIsWeb) {
    request.headers['User-Agent'] =
        'AMID-Offgrid/0.12 (https://github.com/DimasikBog/AMID-Offgrid)';
  }
  return request;
}

bool commonsAudioUrl(String value) {
  final u = Uri.tryParse(value);
  return u != null &&
      u.scheme == 'https' &&
      u.host == 'upload.wikimedia.org' &&
      u.userInfo.isEmpty &&
      (u.port == 443) &&
      u.path.startsWith('/wikipedia/commons/');
}

String plainMusicText(Object? value) {
  final text = (html.parseFragment(value is String ? value : '').text ?? '')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
  return text.substring(0, text.length.clamp(0, 400));
}

class MusicSearchPage {
  const MusicSearchPage(this.tracks, this.nextOffset);
  final List<MusicTrack> tracks;
  final int? nextOffset;
}

class MusicCatalog {
  static const endpoint = 'commons.wikimedia.org';
  static Uri searchUri(String query, int offset) =>
      Uri.https(endpoint, '/w/api.php', {
        'action': 'query',
        'format': 'json',
        'origin': '*',
        'generator': 'search',
        'gsrsearch': '$query filetype:audio',
        'gsrnamespace': '6',
        'gsrlimit': '20',
        'gsroffset': '$offset',
        'prop': 'videoinfo',
        'viprop': 'url|size|mime|mediatype|extmetadata|derivatives',
      });
  static MusicSearchPage parse(Map<String, dynamic> data) {
    if (data.containsKey('error')) {
      throw const FormatException('Каталог тимчасово не відповідає.');
    }
    final pages = ((data['query'] as Map?)?['pages'] as Map?)?.values ?? [];
    final tracks = <MusicTrack>[];
    for (final raw in pages) {
      if (raw is! Map) continue;
      final infos = raw['videoinfo'];
      if (infos is! List || infos.isEmpty || infos.first is! Map) continue;
      final info = infos.first as Map;
      if (info['mediatype'] != 'AUDIO') continue;
      final meta = info['extmetadata'];
      if (meta is! Map) continue;
      String field(String key) => plainMusicText((meta[key] as Map?)?['value']);
      final license = field('LicenseShortName');
      var licenseUrl = field('LicenseUrl');
      final lu = Uri.tryParse(licenseUrl);
      final cc =
          lu != null &&
          lu.scheme == 'https' &&
          lu.host == 'creativecommons.org' &&
          RegExp(
            r'^/(licenses/by(?:-sa)?/[1-4]\.0|licenses/by(?:-sa)?/2\.5|publicdomain/(?:zero|mark)/1\.0)/?$',
          ).hasMatch(lu.path);
      final pd = license == 'Public domain' && field('Copyrighted') == 'False';
      if (!cc && !pd) continue;
      var url = info['url'] as String? ?? '';
      for (final derivative in (info['derivatives'] as List? ?? [])) {
        if (derivative is Map &&
            derivative['type'] == 'audio/mpeg' &&
            derivative['src'] is String &&
            commonsAudioUrl(derivative['src'])) {
          url = derivative['src'];
          break;
        }
      }
      if (!commonsAudioUrl(url)) continue;
      final source = info['descriptionurl'] as String? ?? '';
      final su = Uri.tryParse(source);
      if (su == null || su.scheme != 'https' || su.host != endpoint) continue;
      if (pd && !cc) licenseUrl = source;
      final size = info['size'];
      if (size is! int || size <= 0) continue;
      tracks.add(
        MusicTrack(
          id: 'commons-${raw['pageid']}',
          title: plainMusicText(raw['title']).replaceFirst('File:', ''),
          artist: field('Artist').isEmpty
              ? 'Автор на сторінці джерела'
              : field('Artist'),
          bytes: size,
          mime: 'audio/mpeg',
          source: source,
          license: license,
          licenseUrl: licenseUrl,
          url: url,
        ),
      );
    }
    final next = (data['continue'] as Map?)?['gsroffset'];
    return MusicSearchPage(tracks, next is int ? next : null);
  }

  static Future<MusicSearchPage> search(
    http.Client client,
    String query, {
    int offset = 0,
  }) async {
    final response = await client
        .send(
          musicRequest(
            searchUri(
              query.trim().substring(0, query.trim().length.clamp(0, 120)),
              offset,
            ),
          ),
        )
        .timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      throw StateError('Каталог недоступний (${response.statusCode}).');
    }
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 25),
    )) {
      if (bytes.length + chunk.length > 2 * 1024 * 1024) {
        throw const FormatException('Надто велика відповідь каталогу.');
      }
      bytes.addAll(chunk);
    }
    return parse(jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>);
  }
}
