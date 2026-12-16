import 'dart:async';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

/// A base address uses the firmware's MJPEG server on port 81.
/// Explicit /stream and /capture URLs retain their supplied ports.
Uri cameraFrameUri(String address) {
  final uri = Uri.tryParse(address.trim());
  if (uri == null ||
      uri.scheme != 'http' ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      !['', '/', '/capture', '/stream'].contains(uri.path)) {
    throw const FormatException(
      'Enter the camera stream URL, for example http://192.168.1.100:81/stream.',
    );
  }
  final octets = uri.host.split('.').map(int.tryParse).toList();
  if (octets.length != 4 || octets.any((n) => n == null || n < 0 || n > 255)) {
    throw const FormatException('Use the camera\'s private IPv4 address.');
  }
  final private =
      octets[0] == 10 ||
      (octets[0] == 192 && octets[1] == 168) ||
      (octets[0] == 172 && octets[1]! >= 16 && octets[1]! <= 31);
  if (!private) {
    throw const FormatException(
      'Only a local network camera address is supported.',
    );
  }
  if (uri.path == '' || uri.path == '/') {
    return uri.replace(path: '/stream', port: uri.hasPort ? uri.port : 81);
  }
  return uri;
}

/// Extracts one JPEG, including markers split across network chunks.
/// It never buffers an unbounded stream or an inference backlog.
class JpegFrameReader {
  JpegFrameReader({this.maxBytes = 5 * 1024 * 1024});
  final int maxBytes;
  final BytesBuilder _frame = BytesBuilder(copy: false);
  int _previous = -1, _received = 0;

  /// Bytes of the last chunk used up to the end of the returned frame.
  int consumed = 0;
  bool _started = false, _done = false;
  Uint8List? add(List<int> chunk) {
    if (_done) {
      throw StateError('A frame was already read.');
    }
    var segmentStart = _started ? 0 : -1;
    for (var i = 0; i < chunk.length; i++) {
      final byte = chunk[i];
      if (++_received > maxBytes) {
        throw StateError('Camera frame exceeds 5 MB.');
      }
      if (!_started && _previous == 0xff && byte == 0xd8) {
        _started = true;
        _frame.add([0xff]);
        segmentStart = i;
      } else if (_started && _previous == 0xff && byte == 0xd9) {
        _frame.add(chunk.sublist(segmentStart, i + 1));
        _done = true;
        consumed = i + 1;
        return _frame.takeBytes();
      }
      _previous = byte;
    }
    if (segmentStart >= 0) {
      _frame.add(chunk.sublist(segmentStart));
    }
    return null;
  }
}

/// Every frame of the firmware's MJPEG stream, for a live preview. Cancelling
/// the subscription closes the connection.
Stream<Uint8List> mjpegFrames(
  String address, {
  http.Client Function()? createClient,
  Duration stallTimeout = const Duration(seconds: 5),
}) {
  final client = (createClient ?? http.Client.new)();
  late final StreamController<Uint8List> out;
  out = StreamController<Uint8List>(
    onListen: () async {
      try {
        final response = await client
            .send(
              http.Request('GET', cameraFrameUri(address))
                ..followRedirects = false,
            )
            .timeout(stallTimeout);
        if (!out.hasListener) return;
        if (response.statusCode != 200) {
          throw StateError('Camera returned HTTP ${response.statusCode}.');
        }
        var reader = JpegFrameReader();
        await for (final chunk in response.stream.timeout(stallTimeout)) {
          var rest = chunk;
          while (rest.isNotEmpty && out.hasListener) {
            final frame = reader.add(rest);
            if (frame == null) break;
            out.add(frame);
            rest = rest.sublist(reader.consumed);
            reader = JpegFrameReader();
          }
          if (!out.hasListener) return;
        }
        throw StateError('Camera stream ended.');
      } on TimeoutException {
        if (out.hasListener) {
          out.addError(StateError('Camera stopped sending.'));
        }
      } catch (e) {
        if (out.hasListener) out.addError(e);
      } finally {
        client.close();
        unawaited(out.close());
      }
    },
    onCancel: client.close,
  );
  return out.stream;
}

class Esp32Camera {
  Esp32Camera({
    http.Client Function()? createClient,
    this.timeout = const Duration(seconds: 5),
  }) : _createClient = createClient ?? http.Client.new;
  final http.Client Function() _createClient;
  final Duration timeout;
  http.Client? _active;
  bool _closed = false;
  Future<Uint8List> capture(String address) async {
    if (_closed) {
      throw StateError('Camera connection closed.');
    }
    if (_active != null) {
      throw StateError('A camera frame is already being requested.');
    }
    final request = http.Request('GET', cameraFrameUri(address))
      ..followRedirects = false;
    final client = _createClient();
    _active = client;
    try {
      return await (() async {
        final response = await client.send(request);
        if (response.statusCode != 200) {
          throw StateError(
            'Camera returned HTTP ${response.statusCode}. Check the stream URL and Wi-Fi connection.',
          );
        }
        final type = (response.headers['content-type'] ?? '').toLowerCase();
        if (!type.startsWith('image/jpeg') &&
            !type.startsWith('multipart/x-mixed-replace')) {
          throw StateError('The camera did not return a JPEG or MJPEG stream.');
        }
        final reader = JpegFrameReader();
        await for (final chunk in response.stream) {
          if (_closed) {
            throw StateError('Camera disconnected.');
          }
          final frame = reader.add(chunk);
          if (frame != null) {
            return frame;
          }
        }
        throw StateError(
          'Camera stream ended before a complete JPEG frame arrived.',
        );
      })().timeout(timeout);
    } on TimeoutException {
      throw StateError(
        'Camera timed out. Check Wi-Fi and the stream URL, then reconnect.',
      );
    } finally {
      // Close the sampled MJPEG stream immediately. The next request starts
      // fresh instead of processing old frames while the model was busy.
      client.close();
      _active = null;
    }
  }

  void close() {
    _closed = true;
    _active?.close();
  }
}
