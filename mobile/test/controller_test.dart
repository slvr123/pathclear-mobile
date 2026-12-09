import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/controllers/app_controller.dart';
import 'package:pathclear/model/segmentation.dart';
import 'fakes.dart';

void main() {
  late MemoryStore store;
  late FakeEngine engine;
  late AppController controller;
  setUp(() {
    store = MemoryStore();
    engine = FakeEngine();
    controller = AppController(
      store: store,
      engine: engine,
      speech: FakeSpeech(),
    );
  });
  tearDown(() => controller.dispose());
  test('corrupted storage is never overwritten', () async {
    store.failRead = true;
    await controller.load();
    expect(
      await controller.saveSettings(controller.settings.copyWith(name: 'Sean')),
      false,
    );
    expect(store.writes, 0);
  });
  test('failed save rolls back; retry persists settings', () async {
    await controller.load();
    store.failWrite = true;
    expect(
      await controller.saveSettings(controller.settings.copyWith(name: 'Sean')),
      false,
    );
    expect(controller.settings.name, '');
    store.failWrite = false;
    expect(
      await controller.saveSettings(controller.settings.copyWith(name: 'Sean')),
      true,
    );
    expect(store.settings.name, 'Sean');
  });
  test(
    'canceled frame is discarded and simultaneous requests cannot queue',
    () async {
      await controller.load();
      engine.pending = Completer<Analysis>();
      final request = controller.verifyModel();
      await Future<void>.delayed(Duration.zero);
      await controller.verifyModel();
      expect(engine.calls, 1);
      controller.discardPendingResult();
      engine.pending!.complete(
        Analysis(
          image: Uint8List(0),
          overlay: Uint8List(0),
          mask: Uint8List(1),
          counts: [1, 0, 0, 0, 0, 0, 0, 0, 0, 0],
          inferenceMs: 1,
        ),
      );
      await request;
      expect(controller.analysis, isNull);
      expect(store.activity, isEmpty);
      expect(controller.busy, false);
    },
  );
}
