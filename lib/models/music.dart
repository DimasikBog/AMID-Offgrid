import 'dart:typed_data';

const maxTrackBytes = 32 * 1024 * 1024;
const maxMusicBytes = 512 * 1024 * 1024;
const maxMusicTracks = 200;

String audioMime(Uint8List b) {
  bool at(int n, String s) =>
      b.length >= n + s.length &&
      s.codeUnits.indexed.every((e) => b[n + e.$1] == e.$2);
  if (at(0, 'ID3') || b.length >= 2 && b[0] == 255 && (b[1] & 224) == 224) {
    return 'audio/mpeg';
  }
  if (at(0, 'RIFF') && at(8, 'WAVE')) return 'audio/wav';
  if (at(4, 'ftyp') && b.length >= 12) return 'audio/mp4';
  if (at(0, 'OggS')) return 'audio/ogg';
  if (at(0, 'fLaC')) return 'audio/flac';
  throw const FormatException('Файл не схожий на MP3, M4A, WAV, Ogg або FLAC.');
}

class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.title,
    required this.bytes,
    required this.mime,
    this.artist = 'Власний файл',
    this.source = '',
    this.license = '',
    this.licenseUrl = '',
    this.sha256 = '',
    this.url = '',
  });
  final String id,
      title,
      mime,
      artist,
      source,
      license,
      licenseUrl,
      sha256,
      url;
  final int bytes;
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'bytes': bytes,
    'mime': mime,
    'artist': artist,
    'source': source,
    'license': license,
    'licenseUrl': licenseUrl,
    'sha256': sha256,
    'url': url,
  };
  factory MusicTrack.fromJson(Map<String, dynamic> v) {
    for (final k in [
      'id',
      'title',
      'mime',
      'artist',
      'source',
      'license',
      'licenseUrl',
      'sha256',
      'url',
    ]) {
      if (v[k] is! String || (v[k] as String).length > 2048) {
        throw const FormatException('Пошкоджений опис аудіо.');
      }
    }
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(v['id']) ||
        v['bytes'] is! int ||
        v['bytes'] <= 0 ||
        v['bytes'] > maxTrackBytes) {
      throw const FormatException('Пошкоджений запис аудіо.');
    }
    return MusicTrack(
      id: v['id'],
      title: v['title'],
      bytes: v['bytes'],
      mime: v['mime'],
      artist: v['artist'],
      source: v['source'],
      license: v['license'],
      licenseUrl: v['licenseUrl'],
      sha256: v['sha256'],
      url: v['url'],
    );
  }
}
