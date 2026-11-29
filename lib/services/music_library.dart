import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/music.dart';
import 'cancellable_reader.dart';
import 'music_catalog.dart';
import 'music_storage_native.dart'
    if (dart.library.js_interop) 'music_storage_web.dart';

class MusicLibrary extends ChangeNotifier {
  MusicLibrary(String root, {MusicStorage? storage})
    : storage = storage ?? MusicStorage(root);
  final MusicStorage storage;
  final reader = CancellableReader();
  List<MusicTrack> tracks = [];
  AudioPlayer? _player;
  http.Client? _client;
  final _subscriptions = <StreamSubscription>[];
  bool busy = false, _alive = true, initialized = false;
  bool _canCancel = false;
  bool get canCancel => busy && _canCancel;
  int _epoch = 0;
  String? currentId;
  Duration position = Duration.zero, duration = Duration.zero;
  bool get playing => _player?.state == PlayerState.playing;
  MusicTrack? get current => tracks.where((t) => t.id == currentId).firstOrNull;
  void _notify() {
    if (_alive) notifyListeners();
  }

  Future<T> _run<T>(
    Future<T> Function(int) action, {
    bool cancellable = false,
  }) async {
    if (!_alive || busy) throw StateError('Попередня дія з музикою ще триває.');
    final token = ++_epoch;
    busy = true;
    _canCancel = cancellable;
    _notify();
    try {
      return await action(token);
    } finally {
      busy = false;
      _canCancel = false;
      _client?.close();
      _client = null;
      _notify();
    }
  }

  void _check(int token) {
    if (!_alive || token != _epoch) throw StateError('Дію скасовано.');
  }

  void cancel() {
    _epoch++;
    reader.cancel();
    _client?.close();
  }

  Future<void> initialize() async {
    if (initialized) return;
    tracks = await storage.list();
    initialized = true;
    _notify();
  }

  Future<Uint8List> _read(Stream<List<int>> stream, int token) async {
    final builder = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in reader.read(
      stream.timeout(const Duration(seconds: 25)),
      () => _check(token),
    )) {
      total += chunk.length;
      if (total > maxTrackBytes) {
        throw const FormatException('Один трек — не більше 32 MiB.');
      }
      builder.add(chunk);
    }
    _check(token);
    return builder.takeBytes();
  }

  Future<void> _save(
    Uint8List bytes,
    String title, {
    MusicTrack? source,
  }) async {
    if (bytes.isEmpty || bytes.length > maxTrackBytes) {
      throw const FormatException('Порожній або надто великий трек.');
    }
    final mime = audioMime(bytes), id = crypto.sha256.convert(bytes).toString();
    final track = MusicTrack(
      id: id,
      title: title.trim().isEmpty
          ? 'Без назви'
          : title.substring(0, title.length.clamp(0, 400)),
      bytes: bytes.length,
      mime: mime,
      artist: source?.artist ?? 'Власний файл',
      source: source?.source ?? '',
      license: source?.license ?? 'Власний імпорт',
      licenseUrl: source?.licenseUrl ?? '',
      sha256: id,
      url: source?.url ?? '',
    );
    _canCancel = false;
    _notify();
    try {
      await storage.put(track, bytes);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw StateError(
        'Не вдалося зберегти аудіо. Перевір вільне місце та дозвіл браузера зберігати дані.',
      );
    }
    tracks = await storage.list();
    _notify();
  }

  Future<void> importBytes(Uint8List bytes, String title) =>
      _run((_) => _save(bytes, title));
  Future<void> importFile() => _run((token) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['mp3', 'm4a', 'wav', 'ogg', 'oga', 'opus', 'flac'],
    );
    _check(token);
    if (file == null) return;
    final size = await file.length();
    if (size == null || size <= 0 || size > maxTrackBytes) {
      throw const FormatException('Один трек — від 1 байта до 32 MiB.');
    }
    final bytes = await _read(file.readAsByteStream(), token);
    if (bytes.length != size) {
      throw const FormatException('Файл неповний або змінився.');
    }
    await _save(bytes, file.name);
  }, cancellable: true);
  Future<MusicSearchPage> search(String query, {int offset = 0}) => _run((
    token,
  ) async {
    _client = http.Client();
    final result = await MusicCatalog.search(_client!, query, offset: offset);
    _check(token);
    return result;
  }, cancellable: true);
  Future<void> download(MusicTrack track) => _run((token) async {
    if (!commonsAudioUrl(track.url)) {
      throw const FormatException('Невідоме джерело аудіо.');
    }
    _client = http.Client();
    final response = await _client!
        .send(musicRequest(Uri.parse(track.url)))
        .timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      throw StateError('Завантаження недоступне (${response.statusCode}).');
    }
    if ((response.contentLength ?? 0) > maxTrackBytes) {
      throw const FormatException('Один трек — не більше 32 MiB.');
    }
    final bytes = await _read(response.stream, token);
    _check(token);
    await _save(bytes, track.title, source: track);
  }, cancellable: true);
  AudioPlayer get player {
    if (_player != null) return _player!;
    final p = _player = AudioPlayer();
    _subscriptions.add(
      p.onPositionChanged.listen((v) {
        position = v;
        _notify();
      }),
    );
    _subscriptions.add(
      p.onDurationChanged.listen((v) {
        duration = v;
        _notify();
      }),
    );
    _subscriptions.add(
      p.onPlayerStateChanged.listen((_) {
        _notify();
      }),
    );
    _subscriptions.add(
      p.onPlayerComplete.listen((_) {
        position = Duration.zero;
        _notify();
      }),
    );
    return p;
  }

  Future<void> play(MusicTrack track) => _run((token) async {
    final bytes = await storage.read(track.id);
    _check(token);
    if (bytes == null ||
        crypto.sha256.convert(bytes).toString() != track.sha256) {
      throw const FormatException(
        'Аудіофайл відсутній або пошкоджений. Імпортуй його знову.',
      );
    }
    await player.stop();
    currentId = track.id;
    position = Duration.zero;
    duration = Duration.zero;
    try {
      await player.play(BytesSource(bytes, mimeType: track.mime));
    } catch (_) {
      throw StateError(
        'Не вдалося відтворити цей формат. Спробуй MP3 або WAV.',
      );
    }
    _notify();
  });
  Future<void> pause() async {
    await _player?.pause();
    _notify();
  }

  Future<void> resume() async {
    await _player?.resume();
    _notify();
  }

  Future<void> seek(Duration value) async {
    await _player?.seek(value);
  }

  Future<void> next(int delta) async {
    if (tracks.isEmpty) return;
    final i = tracks.indexWhere((t) => t.id == currentId);
    await play(tracks[(i + delta) % tracks.length]);
  }

  Future<void> delete(MusicTrack track) => _run((_) async {
    if (currentId == track.id) {
      await _player?.stop();
      currentId = null;
    }
    await storage.delete(track.id);
    tracks = await storage.list();
    _notify();
  });
  @override
  void dispose() {
    _alive = false;
    cancel();
    for (final s in _subscriptions) {
      s.cancel().ignore();
    }
    _player?.dispose().ignore();
    storage.close().ignore();
    super.dispose();
  }
}
