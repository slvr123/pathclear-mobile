import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/controllers/app_controller.dart';
import 'package:pathclear/controllers/device_controller.dart';
import 'package:pathclear/controllers/session_controller.dart';
import 'package:pathclear/model/app_data.dart';
import 'package:pathclear/model/segmentation.dart';
import 'package:pathclear/services/esp32_camera.dart';
import 'fakes.dart';

class ControlledCamera extends Esp32Camera {
  Completer<Uint8List>? pending;
  int captures = 0;
  @override
  Future<Uint8List> capture(String address) async {
    captures++;
    return pending?.future ?? Uint8List(1);
  }

  @override
  void close() {}
}

void main() {
  late FakeDevicePlatform platform;
  late DeviceController device;
  late AppController app;
  late SessionController session;
  late ControlledCamera camera;
  late FakeEngine engine;
  setUp(() async {
    platform = FakeDevicePlatform();
    device = DeviceController(platform);
    engine = FakeEngine();
    camera = ControlledCamera();
    app = AppController(
      store: MemoryStore()
        ..settings = const AppSettings(
          onboarded: true,
          cameraAddress: 'http://192.168.1.9:81/stream',
        ),
      engine: engine,
      speech: FakeSpeech(),
    );
    await app.load();
    await device.initialize();
    session = SessionController(
      app: app,
      device: device,
      createRemote: () => camera,
    );
  });
  tearDown(() async {
    session.dispose();
    device.dispose();
    app.dispose();
    await platform.close();
  });
  Future<void> ready() async {
    await device.testAudio(.45);
    device.confirmAudio();
  }

  test('first audio check does not report an interrupted session', () async {
    await ready();
    expect(session.phase, SessionPhase.idle);
    expect(app.error, isNull);
  });

  test(
    'pause during audio refresh prevents a late connection attempt',
    () async {
      await ready();
      final starting = session.start();
      await session.pause();
      await starting;
      expect(camera.captures, 0);
      expect(platform.starts, 0);
    },
  );

  test(
    'start requires hearing confirmation, not merely a connected speaker',
    () async {
      await session.start();
      expect(platform.starts, 0);
      expect(camera.captures, 0);
      await device.testAudio(.45);
      await session.start();
      expect(platform.starts, 0);
      device.confirmAudio();
      await session.start();
      expect(platform.starts, 1);
      await session.pause();
    },
  );
  test(
    'pause while connecting discards the late frame and never starts service',
    () async {
      await ready();
      camera.pending = Completer<Uint8List>();
      final starting = session.start();
      await Future<void>.delayed(Duration.zero);
      await session.pause();
      camera.pending!.complete(Uint8List(1));
      await starting;
      expect(session.phase, SessionPhase.paused);
      expect(session.frame, isNull);
      expect(platform.starts, 0);
    },
  );
  test(
    'pause during Android service startup stops late service success',
    () async {
      await ready();
      platform.pendingStart = Completer<void>();
      final starting = session.start();
      await Future<void>.delayed(Duration.zero);
      await session.pause();
      platform.pendingStart!.complete();
      await starting;
      expect(platform.active, false);
      expect(session.running, false);
      expect(engine.calls, 0);
    },
  );
  test(
    'audio loss interrupts processing and cannot publish a pending result',
    () async {
      await ready();
      engine.pending = Completer<Analysis>();
      await session.start();
      await Future<void>.delayed(Duration.zero);
      await platform.disconnect();
      await Future<void>.delayed(Duration.zero);
      engine.pending!.complete(
        Analysis(
          image: Uint8List(0),
          overlay: Uint8List(0),
          mask: Uint8List(1),
          counts: [1, 0, 0, 0, 0, 0, 0, 0, 0, 0],
          inferenceMs: 1,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(device.confirmed, false);
      expect(session.phase, SessionPhase.interrupted);
      expect(platform.active, false);
      expect(app.analysis, isNull);
    },
  );
  test('changing the output invalidates the audio check', () async {
    await ready();
    expect(device.ready, true);
    platform.outputId = 'another-headset';
    await device.refresh();
    expect(device.ready, false);
    expect(device.testPlayed, false);
  });
  test(
    'old incoming frames are rejected instead of presented as current',
    () async {
      await app.analyzeImage(
        Uint8List(1),
        'Eyewear camera',
        receivedAt: DateTime.now().subtract(const Duration(seconds: 30)),
      );
      expect(app.analysis, isNull);
      expect(app.error, contains('out of date'));
    },
  );
  test(
    'TalkBack suppresses automatic summaries but permits an explicit repeat',
    () async {
      app.talkBackActive = true;
      await app.analyzeImage(Uint8List(1), 'Photo');
      expect((app.speech as FakeSpeech).spoken, isEmpty);
      await app.repeatResult();
      expect(
        (app.speech as FakeSpeech).spoken.single,
        contains('Last result from Photo'),
      );
    },
  );
}
