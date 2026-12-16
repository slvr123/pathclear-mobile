import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pathclear/services/esp32_camera.dart';

void main() {
  test('live stream times out even before HTTP headers arrive', () async {
    final client = SlowConnection();
    final feed = mjpegFrames(
      'http://192.168.4.1',
      createClient: () => client,
      stallTimeout: const Duration(milliseconds: 20),
    );
    await expectLater(feed.first, throwsStateError);
    expect(client.closed, isTrue);
  });
  final jpeg = [255, 216, 1, 2, 3, 255, 217];
  final wire = [
    ...ascii.encode(
      '--frame\r\nContent-Type: image/jpeg\r\nContent-Length: 7\r\n\r\n',
    ),
    ...jpeg,
    ...ascii.encode('\r\n--frame\r\n'),
  ];
  test(
    'MJPEG frame survives every two-chunk split, including JPEG markers',
    () {
      for (var split = 0; split <= wire.length; split++) {
        final reader = JpegFrameReader();
        final first = reader.add(wire.sublist(0, split));
        final result = first ?? reader.add(wire.sublist(split));
        expect(result, jpeg, reason: 'split $split');
      }
      final reader = JpegFrameReader();
      Uint8List? result;
      for (final byte in wire) {
        result = reader.add([byte]);
        if (result != null) {
          break;
        }
      }
      expect(result, jpeg);
    },
  );
  test('frame reader bounds malformed and oversized streams', () {
    expect(
      () => JpegFrameReader(maxBytes: 10).add(List.filled(11, 0)),
      throwsStateError,
    );
  });
  test('stream samples one frame and closes its connection', () async {
    final client = TrackingClient(wire);
    final camera = Esp32Camera(createClient: () => client);
    expect(await camera.capture('http://192.168.1.2:81/stream'), jpeg);
    expect(client.closed, true);
    camera.close();
  });
  test(
    'truncated frame and timed out stream fail instead of claiming connection',
    () async {
      final truncated = Esp32Camera(
        createClient: () => MockClient(
          (_) async => http.Response.bytes(
            [255, 216],
            200,
            headers: {'content-type': 'image/jpeg'},
          ),
        ),
      );
      await expectLater(
        truncated.capture('http://10.0.0.1/capture'),
        throwsStateError,
      );
      final client = HangingClient();
      final hanging = Esp32Camera(
        createClient: () => client,
        timeout: const Duration(milliseconds: 20),
      );
      await expectLater(
        hanging.capture('http://10.0.0.1:81/stream'),
        throwsStateError,
      );
      expect(client.closed, true);
    },
  );
  test(
    'live preview yields every frame, even two in one network chunk',
    () async {
      final second = [255, 216, 9, 255, 217];
      final body = [
        ...wire,
        ...ascii.encode('Content-Length: 5\r\n\r\n'),
        ...second,
      ];
      final frames = await mjpegFrames(
        'http://192.168.4.1',
        createClient: () => MockClient(
          (_) async => http.Response.bytes(
            body,
            200,
            headers: {'content-type': 'multipart/x-mixed-replace'},
          ),
        ),
      ).take(2).toList();
      expect(frames, [jpeg, second]);
    },
  );
}

class SlowConnection extends http.BaseClient {
  bool closed = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      Completer<http.StreamedResponse>().future;
  @override
  void close() => closed = true;
}

class TrackingClient extends http.BaseClient {
  TrackingClient(this.wire);
  final List<int> wire;
  bool closed = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(
        Stream.fromIterable([wire]),
        200,
        headers: {'content-type': 'multipart/x-mixed-replace;boundary=frame'},
      );
  @override
  void close() {
    closed = true;
  }
}

class HangingClient extends http.BaseClient {
  bool closed = false;
  final stream = StreamController<List<int>>();
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(
        stream.stream,
        200,
        headers: {'content-type': 'multipart/x-mixed-replace;boundary=frame'},
      );
  @override
  void close() {
    closed = true;
    stream.close();
  }
}
