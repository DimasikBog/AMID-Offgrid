import 'dart:typed_data';

import 'package:idb_shim/idb_browser.dart';

import '../models/music.dart';

class MusicStorage {
  MusicStorage(String root);
  Future<Database>? _opening;
  Future<Database> get db => _opening ??= idbFactoryWeb.open(
    'amid-offgrid-music',
    version: 1,
    onUpgradeNeeded: (event) {
      event.database.createObjectStore('tracks');
      event.database.createObjectStore('audio');
    },
  );
  Future<List<MusicTrack>> list() async {
    final tx = (await db).transaction('tracks', idbModeReadOnly);
    final rows = await tx.objectStore('tracks').getAll();
    await tx.completed;
    return [
      for (final row in rows)
        MusicTrack.fromJson(Map<String, dynamic>.from(row as Map)),
    ];
  }

  Future<void> put(MusicTrack track, Uint8List bytes) async {
    if (bytes.length != track.bytes || bytes.length > maxTrackBytes) {
      throw const FormatException('Неправильний розмір аудіо.');
    }
    final tx = (await db).transactionList([
      'tracks',
      'audio',
    ], idbModeReadWrite);
    final store = tx.objectStore('tracks');
    if (await store.getObject(track.id) != null) {
      await tx.completed;
      return;
    }
    final rows = await store.getAll();
    final total = rows.fold<int>(
      0,
      (sum, row) => sum + ((row as Map)['bytes'] as int),
    );
    if (rows.length >= maxMusicTracks || total + bytes.length > maxMusicBytes) {
      tx.abort();
      try {
        await tx.completed;
      } catch (_) {
        /* Expected abort. */
      }
      throw const FormatException(
        'Ліміт музики: 200 треків або 512 MiB. Видали зайве.',
      );
    }
    await store.put(track.toJson(), track.id);
    await tx.objectStore('audio').put(bytes, track.id);
    await tx.completed;
  }

  Future<Uint8List?> read(String id) async {
    final tx = (await db).transaction('audio', idbModeReadOnly);
    final bytes = await tx.objectStore('audio').getObject(id);
    await tx.completed;
    return bytes == null
        ? null
        : Uint8List.fromList((bytes as List).cast<int>());
  }

  Future<void> delete(String id) async {
    final tx = (await db).transactionList([
      'tracks',
      'audio',
    ], idbModeReadWrite);
    await tx.objectStore('tracks').delete(id);
    await tx.objectStore('audio').delete(id);
    await tx.completed;
  }

  Future<void> close() async {
    if (_opening != null) (await _opening!).close();
  }
}
