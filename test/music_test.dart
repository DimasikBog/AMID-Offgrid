import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:amid_offgrid/models/music.dart';
import 'package:amid_offgrid/services/music_catalog.dart';
import 'package:amid_offgrid/services/music_library.dart';
import 'package:amid_offgrid/services/music_storage_native.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('audio headers reject documents and accept common offline formats', () {
    expect(
      audioMime(Uint8List.fromList(ascii.encode('RIFF1234WAVEfmt '))),
      'audio/wav',
    );
    expect(
      audioMime(Uint8List.fromList(ascii.encode('ID3test'))),
      'audio/mpeg',
    );
    expect(
      () => audioMime(Uint8List.fromList(utf8.encode('<html>login</html>'))),
      throwsFormatException,
    );
  });
  test(
    'music is deduplicated, survives reopen, and can be deleted independently',
    () async {
      sqfliteFfiInit();
      final root = await Directory.systemTemp.createTemp('amid-music-');
      final bytes = Uint8List.fromList(ascii.encode('RIFF1234WAVEfmt '));
      var storage = MusicStorage(root.path, factory: databaseFactoryFfi);
      var library = MusicLibrary(root.path, storage: storage);
      try {
        await library.initialize();
        await library.importBytes(bytes, 'Own recording.wav');
        await library.importBytes(bytes, 'Duplicate.wav');
        expect(library.tracks, hasLength(1));
        final id = library.tracks.single.id;
        expect(await storage.read(id), bytes);
        await storage.close();
        library.dispose();
        storage = MusicStorage(root.path, factory: databaseFactoryFfi);
        library = MusicLibrary(root.path, storage: storage);
        await library.initialize();
        expect(library.tracks.single.title, 'Own recording.wav');
        await library.delete(library.tracks.single);
        expect(library.tracks, isEmpty);
        expect(await storage.read(id), isNull);
        await expectLater(
          library.importBytes(Uint8List.fromList([1, 2, 3]), 'bad.mp3'),
          throwsFormatException,
        );
        expect(library.tracks, isEmpty);
      } finally {
        await storage.close();
        library.dispose();
        await root.delete(recursive: true);
      }
    },
  );
  test(
    'corrupt audio is rejected before creating the playback platform',
    () async {
      sqfliteFfiInit();
      final root = await Directory.systemTemp.createTemp('amid-corrupt-music-');
      final storage = MusicStorage(root.path, factory: databaseFactoryFfi),
          library = MusicLibrary(
            root.path,
            storage: MusicStorage(root.path, factory: databaseFactoryFfi),
          );
      try {
        final bytes = Uint8List.fromList(ascii.encode('RIFF1234WAVEfmt '));
        final id = sha256.convert([0]).toString();
        final track = MusicTrack(
          id: id,
          title: 'Broken',
          bytes: bytes.length,
          mime: 'audio/wav',
          sha256: id,
        );
        await storage.put(track, bytes);
        await library.initialize();
        await expectLater(library.play(track), throwsFormatException);
        expect(library.playing, isFalse);
      } finally {
        library.dispose();
        await storage.close();
        await root.delete(recursive: true);
      }
    },
  );
  test('catalog allows verified source hosts and licenses, keeps attribution as plain text', () {
    Map<String, dynamic> page({
      String license = 'https://creativecommons.org/licenses/by-sa/4.0',
      String url =
          'https://upload.wikimedia.org/wikipedia/commons/a/a1/song.ogg',
    }) => {
      'pageid': 1,
      'title': 'File:Example.ogg',
      'videoinfo': [
        {
          'mediatype': 'AUDIO',
          'size': 100,
          'url': url,
          'descriptionurl':
              'https://commons.wikimedia.org/wiki/File:Example.ogg',
          'extmetadata': {
            'LicenseShortName': {'value': 'CC BY-SA 4.0'},
            'LicenseUrl': {'value': license},
            'Artist': {'value': '<a href="x">Composer &amp; Band</a>'},
          },
          'derivatives': [
            {
              'type': 'audio/mpeg',
              'src': 'https://upload.wikimedia.org/wikipedia/commons/transcoded/a/a1/song.ogg/song.ogg.mp3',
            },
          ],
        },
      ],
    };
    final good = MusicCatalog.parse({
      'query': {
        'pages': {'1': page()},
      },
      'continue': {'gsroffset': 20},
    });
    expect(good.tracks.single.artist, 'Composer & Band');
    expect(good.tracks.single.url, endsWith('.mp3'));
    expect(good.nextOffset, 20);
    expect(
      MusicCatalog.parse({
        'query': {
          'pages': {'1': page(license: 'https://example.com/free')},
        },
      }).tracks,
      isEmpty,
    );
    for (final url in [
      'http://upload.wikimedia.org/wikipedia/commons/a.mp3',
      'https://upload.wikimedia.org.evil/wikipedia/commons/a.mp3',
      'https://user@upload.wikimedia.org/wikipedia/commons/a.mp3',
      'https://upload.wikimedia.org:444/wikipedia/commons/a.mp3',
    ]) {
      expect(commonsAudioUrl(url), isFalse);
    }
  });
}
