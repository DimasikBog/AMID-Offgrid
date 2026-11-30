import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../models/data.dart';
import '../models/street_map.dart';
import '../models/walking_network.dart';
import 'backup_codec.dart';
import 'cancellable_reader.dart';

class WalkingDownload {
  WalkingDownload({
    http.Client Function()? clientFactory,
    this.timeout = const Duration(seconds: 45),
  }) : _clientFactory = clientFactory ?? http.Client.new;
  final http.Client Function() _clientFactory;
  final Duration timeout;
  http.Client? _client;
  Completer<Json>? _active;
  CancellableReader? _reader;
  bool _disposed = false;

  Future<Json> download(
    StreetBounds bounds,
    String title, {
    String endpoint = walkingEndpoint,
  }) async {
    if (_disposed || _active != null) {
      throw StateError('Завантаження вже триває або закрите.');
    }
    final name = title.trim();
    if (!walkingEndpoints.values.contains(endpoint)) {
      throw const FormatException('Невідоме джерело шляхів.');
    }
    if (name.isEmpty || name.length > 100) {
      throw const FormatException('Назва: від 1 до 100 символів.');
    }
    final query = walkingQuery(bounds), client = _clientFactory();
    final operation = Completer<Json>();
    final reader = CancellableReader();
    _reader = reader;
    _client = client;
    _active = operation;
    final timer = Timer(timeout, () {
      if (!operation.isCompleted) {
        operation.completeError(
          TimeoutException(
            'Підготовка мережі тривала надто довго. Спробуй меншу область.',
          ),
        );
        client.close();
        reader.cancel();
      }
    });
    unawaited(() async {
      try {
        void check() {
          if (_disposed || operation.isCompleted) {
            throw const OperationCancelled();
          }
        }

        final request = http.Request('POST', Uri.parse(endpoint))
          ..followRedirects = false
          ..bodyFields = {'data': query};
        if (!kIsWeb) {
          request.headers['User-Agent'] =
              'AMID-Offgrid (+https://github.com/DimasikBog/AMID-Offgrid)';
        }
        final response = await client.send(request);
        if (_disposed || operation.isCompleted) {
          await response.stream.listen((_) {}).cancel();
        }
        check();
        if (response.statusCode != 200) {
          await response.stream.listen((_) {}).cancel();
          throw StateError(
            'Джерело шляхів відповіло HTTP ${response.statusCode}. Спробуй пізніше або обери інше джерело.',
          );
        }
        if ((response.contentLength ?? 0) > maxWalkingResponse) {
          await response.stream.listen((_) {}).cancel();
          throw const FormatException('Область завелика. Наблизь карту.');
        }
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in reader.read(response.stream, check)) {
          check();
          if (bytes.length + chunk.length > maxWalkingResponse) {
            throw const FormatException('Область завелика. Наблизь карту.');
          }
          bytes.add(chunk);
        }
        check();
        final pack = await compute(decodeWalkingPack, {
          'text': utf8.decode(bytes.takeBytes()),
          'id': 'walking-${const Uuid().v4()}',
          'title': name,
          'endpoint': endpoint,
          'bounds': bounds.json,
        });
        check();
        operation.complete(pack);
      } catch (error, stack) {
        if (!operation.isCompleted) operation.completeError(error, stack);
      } finally {
        client.close();
      }
    }());
    try {
      return await operation.future;
    } finally {
      timer.cancel();
      reader.cancel();
      client.close();
      if (identical(_active, operation)) {
        _active = null;
        _client = null;
        _reader = null;
      }
    }
  }

  void cancel() {
    final active = _active;
    if (active != null && !active.isCompleted) {
      active.completeError(const OperationCancelled());
    }
    _client?.close();
    _reader?.cancel();
  }

  void dispose() {
    _disposed = true;
    cancel();
  }
}
