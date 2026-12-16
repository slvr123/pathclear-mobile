import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pathclear/controllers/live_perception_controller.dart';
import 'package:pathclear/model/segmentation.dart';
import 'package:pathclear/services/engine.dart';
import 'package:pathclear/services/glasses_ble.dart';

class DelayedEngine implements FrameEngine {
  final calls = <(int, int)>[];
  final pending = <Completer<Analysis>>[];
  @override
  Future<Analysis> analyzeFrame(Uint8List bytes, int quarterTurns) {
    calls.add((bytes.first, quarterTurns));
    final job = Completer<Analysis>();
    pending.add(job);
    return job.future;
  }

  void finish(int index) {
    final data = Uint8List.fromList([calls[index].$1]);
    pending[index].complete(
      Analysis(
        image: data,
        overlay: data,
        mask: data,
        blended: data,
        counts: List.filled(10, 0),
        inferenceMs: 42,
      ),
    );
  }

  @override
  void dispose() {}
}

void main() {
  test(
    'rotation and letterboxing keep all four corners and exclude padded classes',
    () {
      final source = img.Image(width: 4, height: 3)
        ..setPixelRgb(0, 0, 255, 0, 0)
        ..setPixelRgb(3, 0, 0, 255, 0)
        ..setPixelRgb(0, 2, 0, 0, 255)
        ..setPixelRgb(3, 2, 255, 255, 255);
      final frame = prepareFrame(source, 1);
      final fit = frame.fit;
      expect((fit.width, fit.height, fit.left), (384, 512, 320));
      List<double> pixel(int x, int y) {
        final start = fit.index(x, y) * 3;
        return frame.input.sublist(start, start + 3);
      }

      expect(pixel(0, 0), [0, 0, 1]);
      expect(pixel(383, 0), [1, 0, 0]);
      expect(pixel(0, 511), [1, 1, 1]);
      expect(pixel(383, 511), [0, 1, 0]);
      final logits = Float32List(modelWidth * modelHeight * 10);
      for (var p = 0; p < modelWidth * modelHeight; p++) {
        logits.fillRange(p * 10 + 7, p * 10 + 10, -1e9);
        logits[p * 10 + 5] = 1;
      }
      for (var y = 0; y < fit.height; y++) {
        for (var x = 0; x < fit.width; x++) {
          logits[fit.index(x, y) * 10 + (x < 192 ? 2 : 3)] = 2;
        }
      }
      final result = renderAnalysis(frame.input, logits, 3, frame: fit);
      expect(result.counts[5], 0);
      expect(result.counts[2], 192 * 512);
      expect(result.mask.sublist(191, 193), [2, 3]);
      for (final bytes in [result.image, result.overlay, result.blended!]) {
        final image = img.decodePng(bytes)!;
        expect((image.width, image.height), (384, 512));
      }
      final mask = img.decodePng(result.overlay)!;
      expect(mask.getPixel(191, 0).r, 220);
      expect(mask.getPixel(192, 0).r, 0);
      final blend = img.decodePng(result.blended!)!;
      expect(blend.getPixel(0, 0).b, (255 * 55 + 60 * 45) ~/ 100);
      expect(prepareFrame(source, 0).fit.width, 683);
      expect(prepareFrame(source, 2).fit.width, 683);
      expect(prepareFrame(source, 3).fit.width, 384);
    },
  );

  testWidgets(
    'one in flight, only newest pending, no old results across rotation, pause, or disconnect',
    (tester) async {
      final engine = DelayedEngine();
      final frames = StreamController<Uint8List>.broadcast(sync: true);
      final session = LivePerceptionController(
        offline: false,
        engineFactory: () => engine,
        camera: (url) {
          expect(url, 'http://192.168.4.1:81/stream');
          return frames.stream;
        },
      )..connect('192.168.4.1');
      void send(int id) => frames.add(Uint8List.fromList([id]));
      for (var i = 1; i <= 100; i++) {
        send(i);
      }
      expect(engine.calls, [(1, 1)]);
      engine.finish(0);
      await tester.pump();
      expect(session.result!.image.single, 1);
      expect(session.original.value!.single, 100);
      expect(engine.calls.last, (100, 1));
      session.rotate();
      send(101);
      engine.finish(1);
      await tester.pump();
      expect(session.result, isNull);
      expect(engine.calls.last, (101, 2));
      session.pause();
      expect(frames.hasListener, isFalse);
      engine.finish(2);
      await tester.pump();
      expect(session.result, isNull);
      session.restart();
      send(102);
      session.connect(null);
      engine.finish(3);
      await tester.pump();
      expect(session.original.value, isNull);
      expect(session.result, isNull);
      session.connect('192.168.4.1');
      send(103);
      frames.addError(StateError('lost Wi-Fi'));
      engine.finish(4);
      await tester.pump();
      expect(session.cameraError, isNotNull);
      expect(session.result, isNull);
      expect(frames.hasListener, isFalse);
      session.dispose();
      await frames.close();
    },
  );

  testWidgets(
    'missing, invalid, repeated, expired and disconnected ToF values',
    (tester) async {
      final distance = DistanceMonitor();
      expect(distance.value.status, RangeStatus.missing);
      for (final bytes in <List<int>>[
        [],
        [1],
        [1, 2, 3],
        [0, 0],
        [255, 255],
        [161, 15],
        [-1, 1],
      ]) {
        distance.receive(bytes);
        expect(distance.value, (status: RangeStatus.invalid, mm: null));
      }
      distance.receive([220, 5]);
      await tester.pump(const Duration(milliseconds: 900));
      distance.receive([220, 5]);
      await tester.pump(const Duration(milliseconds: 900));
      expect(distance.value, (status: RangeStatus.valid, mm: 1500));
      await tester.pump(const Duration(milliseconds: 101));
      expect(distance.value, (status: RangeStatus.stale, mm: null));
      distance.receive([160, 15]);
      expect(distance.value.mm, 4000);
      distance.clear();
      await tester.pump(const Duration(seconds: 2));
      expect(distance.value, (status: RangeStatus.missing, mm: null));
      distance.dispose();
      expect(reportedThreshold({'thr': '1500'}), 1500);
      for (final invalid in ['', '0', '3501', 'NaN']) {
        expect(reportedThreshold({'thr': invalid}), isNull);
      }
    },
  );
}
