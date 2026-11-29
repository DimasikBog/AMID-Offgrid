import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/music.dart';
import 'native_database.dart';

class MusicStorage {
  MusicStorage(this.root, {DatabaseFactory? factory})
    : factory = factory ?? nativeDatabaseFactory;
  final String root;
  final DatabaseFactory factory;
  Future<Database>? _opening;
  Future<Database> get db => _opening ??= factory.openDatabase(
    p.join(root, 'music.sqlite'),
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE tracks(id TEXT PRIMARY KEY, metadata TEXT NOT NULL, size INTEGER NOT NULL, audio BLOB NOT NULL)',
        );
      },
    ),
  );
  Future<List<MusicTrack>> list() async => [
    for (final row in await (await db).query('tracks', columns: ['metadata']))
      MusicTrack.fromJson(jsonDecode(row['metadata'] as String)),
  ];
  Future<void> put(MusicTrack track, Uint8List bytes) async {
    if (bytes.length != track.bytes || bytes.length > maxTrackBytes) {
      throw const FormatException('Неправильний розмір аудіо.');
    }
    await (await db).transaction((tx) async {
      if ((await tx.query(
        'tracks',
        columns: ['id'],
        where: 'id=?',
        whereArgs: [track.id],
      )).isNotEmpty) {
        return;
      }
      final rows = await tx.rawQuery(
        'SELECT COUNT(*) AS n, COALESCE(SUM(size),0) AS total FROM tracks',
      );
      if ((rows.first['n'] as num) >= maxMusicTracks ||
          (rows.first['total'] as num) + bytes.length > maxMusicBytes) {
        throw const FormatException(
          'Ліміт музики: 200 треків або 512 MiB. Видали зайве.',
        );
      }
      await tx.insert('tracks', {
        'id': track.id,
        'metadata': jsonEncode(track.toJson()),
        'size': bytes.length,
        'audio': bytes,
      });
    });
  }

  Future<Uint8List?> read(String id) async {
    final rows = await (await db).query(
      'tracks',
      columns: ['audio'],
      where: 'id=?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : rows.first['audio'] as Uint8List;
  }

  Future<void> delete(String id) async {
    await (await db).delete('tracks', where: 'id=?', whereArgs: [id]);
  }

  Future<void> close() async {
    if (_opening != null) await (await _opening!).close();
  }
}
