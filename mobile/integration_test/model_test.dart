import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/io_client.dart';
import 'package:pathclear/controllers/live_perception_controller.dart';
import 'package:pathclear/services/esp32_camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:image/image.dart' as img;
import 'package:pathclear/services/engine_native.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android native model and photo path match the reference mask', (
    tester,
  ) async {
    final engine = NativeEngine();
    try {
      final reference = await engine.verifyReference();
      expect(reference.agreement, greaterThanOrEqualTo(.999));
      final asset = await rootBundle.load('assets/reference/source_rgb.png');
      final photo = await engine.analyze(
        asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes),
      );
      var same = 0;
      for (var i = 0; i < photo.mask.length; i++) {
        if (photo.mask[i] == reference.mask[i]) {
          same++;
        }
      }
      expect(same / photo.mask.length, greaterThanOrEqualTo(.999));
      final street = img.decodePng(
        asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes),
      )!;
      final sideways = img.encodePng(img.copyRotate(street, angle: 270));
      final frame = await engine.analyzeFrame(sideways, 1);
      expect(frame.mask, orderedEquals(photo.mask));
      expect(frame.image, orderedEquals(photo.image));
      expect(frame.blended, isNotNull);
      // Emulator timing is diagnostic, not phone performance.
      // ignore: avoid_print
      print(
        'REFERENCE_AGREEMENT=${reference.agreement}; PHOTO_AGREEMENT=${same / photo.mask.length}; INFERENCE_MS=${photo.inferenceMs}',
      );
    } finally {
      engine.dispose();
    }
  });

  testWidgets(
    'sideways MJPEG reaches the native model continuously and pauses',
    (tester) async {
      final data = await rootBundle.load('assets/reference/source_rgb.png');
      final source = img.decodePng(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      )!;
      final jpeg = img.encodeJpg(
        img.copyRotate(img.copyResize(source, width: 480), angle: 270),
      );
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      Timer? sender;
      server.listen((request) {
        final output = request.response;
        output.headers.set(
          'content-type',
          'multipart/x-mixed-replace;boundary=frame',
        );
        output.bufferOutput = false;
        sender = Timer.periodic(const Duration(milliseconds: 200), (_) {
          output.add('--frame\r\nContent-Type: image/jpeg\r\n\r\n'.codeUnits);
          output.add(jpeg);
          output.add([13, 10]);
        });
        output.done.then<void>(
          (_) => sender?.cancel(),
          onError: (Object _) => sender?.cancel(),
        );
      });
      final session = LivePerceptionController(
        offline: false,
        camera: (url) => mjpegFrames(
          url,
          createClient: () => IOClient(
            HttpClient()..findProxy = (_) => 'PROXY 127.0.0.1:${server.port}',
          ),
        ),
      );
      try {
        final done = Completer<void>();
        final results = <Object>{};
        session.addListener(() {
          if (done.isCompleted) return;
          if (session.result case final result?) results.add(result);
          final error = session.modelError ?? session.cameraError;
          if (error != null) {
            done.completeError(StateError(error));
          } else if (results.length >= 2 && session.fps != null) {
            done.complete();
          }
        });
        session.connect('192.168.4.1');
        await done.future.timeout(const Duration(seconds: 75));
        expect(session.fps, greaterThan(0));
        final result = session.result!;
        expect((result.width, result.height), (1024, 512));
        expect(result.leadingClasses, isNotEmpty);
        expect(result.blended, isNotNull);
        session.pause();
        expect(session.streaming, isFalse);
        expect(session.result, same(result));
      } finally {
        sender?.cancel();
        session.dispose();
        await server.close(force: true);
      }
    },
  );
}
