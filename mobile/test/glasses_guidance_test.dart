import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/controllers/live_perception_controller.dart';
import 'package:pathclear/model/companion_settings.dart';
import 'package:pathclear/model/device_state.dart';
import 'package:pathclear/model/pathclear_event.dart';
import 'package:pathclear/model/segmentation.dart';
import 'package:pathclear/services/companion_device.dart';
import 'package:pathclear/services/engine_contract.dart';
import 'package:pathclear/services/glasses_ble.dart';
import 'package:pathclear/services/glasses_guidance.dart';
import 'package:pathclear/services/proximity_fusion.dart';
import 'package:pathclear/ui/companion_app.dart';
import 'companion_fakes.dart';

const enabled = CompanionSettings(
  onboarded: true,
  voiceEnabled: true,
  personAlerts: true,
  frequency: AlertFrequency.moreOften,
);
const standalone = PathClearDeviceState(
  connected: true,
  cameraReady: true,
  tofReady: true,
  standaloneAIReady: true,
  currentMode: PerceptionMode.standalone,
);
const phone = PathClearDeviceState(
  connected: true,
  cameraReady: true,
  tofReady: true,
  phoneModelReady: true,
  currentMode: PerceptionMode.full,
);

class FakeLink extends MockDeviceRepository implements AlertLink {
  final samples = StreamController<int?>.broadcast(sync: true);
  final writes = <int>[];
  final DistanceMonitor monitor = DistanceMonitor();
  @override
  DistanceMonitor get distance => monitor;
  @override
  bool get isMock => false;
  @override
  String? glassesIp = '192.168.4.1';
  @override
  String? get firmware => '0.2.0';
  @override
  int? thresholdMm = 1500;
  @override
  String? get linkProblem => null;
  @override
  Stream<int?> get packets => samples.stream;
  @override
  Future<void> sendHotspot(String ssid, String password) =>
      throw UnsupportedError('No provisioning');
  Completer<bool>? blocked;
  @override
  Future<bool> transmit(int id) async {
    writes.add(id);
    return blocked?.future ?? Future.value(true);
  }

  @override
  void dispose() {
    samples.close();
    monitor.dispose();
    super.dispose();
  }
}

class MaskEngine implements FrameEngine {
  int label = 3;
  @override
  Future<Analysis> analyzeFrame(Uint8List bytes, int quarterTurns) async =>
      Analysis(
        width: 90,
        height: 60,
        image: bytes,
        overlay: bytes,
        blended: bytes,
        mask: Uint8List(5400)..fillRange(0, 5400, label),
        counts: List.filled(10, 0),
        inferenceMs: 50,
      );
  @override
  void dispose() {}
}

class Bench {
  DateTime time = DateTime(2026);
  final link = FakeLink();
  final frames = StreamController<Uint8List>.broadcast(sync: true);
  final engine = MaskEngine();
  final urls = <String>[];
  late final video = LivePerceptionController(
    offline: false,
    clock: () => time,
    engineFactory: () => engine,
    camera: (url) {
      urls.add(url);
      return frames.stream;
    },
  );
  late final live = GlassesGuidance(link, camera: video, clock: () => time);
  void send([int? mm = 1000]) => link.samples.add(mm);
  void frame() => frames.add(Uint8List(1));
  void close() {
    live.dispose();
    link.dispose();
    frames.close();
  }
}

void main() {
  testWidgets(
    'a failed write invalidates the session and a new mode clears a pending alert',
    (t) async {
      final b = Bench();
      addTearDown(b.close);
      b.live.update(phone, enabled);
      await b.live.start(PerceptionMode.full);
      b.frame();
      b.send();
      await t.pump();
      b.link.blocked = Completer<bool>();
      b.send();
      b.send();
      b.send();
      expect(b.link.writes.last, 6);
      b.live.update(standalone, enabled);
      b.link.blocked!.complete(true);
      await t.pump();
      expect(b.live.lastClip, isNull);
      b.link.blocked = Completer<bool>()..complete(false);
      await t.pump(const Duration(milliseconds: 250));
      expect(b.live.status, contains('write failed'));
      await b.live.stop();
    },
  );

  testWidgets(
    'live controls fit small screens at 200 percent text and have accessible labels',
    (t) async {
      t.view.physicalSize = const Size(320, 850);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = t.ensureSemantics();
      final b = Bench();
      final h = CompanionHarness(
        device: b.link,
        perception: b.live,
        settings: enabled,
      );
      await h.controller.load();
      await t.pumpWidget(PathClearCompanionApp(controller: h.controller));
      await t.pumpAndSettle();
      for (final label in ['Start live alerts', 'Join glasses Wi-Fi']) {
        if (label.startsWith('Join')) {
          await t.tap(find.text('Device').last);
          await t.pumpAndSettle();
        }
        await t.scrollUntilVisible(
          find.text(label),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      }
      await t.pumpWidget(const SizedBox());
      h.controller.dispose();
      h.events.dispose();
      await b.frames.close();
      semantics.dispose();
    },
  );

  test(
    'vehicle priority, person across corridor only, weak or old masks give generic warnings',
    () {
      final now = DateTime(2026);
      PathClearEvent? decide(
        Corridor? corridor, {
        int age = 100,
        CompanionSettings settings = enabled,
      }) {
        final fusion = ProximityFusion();
        PathClearEvent? run() => fusion.sample(
          mm: 1000,
          thresholdMm: 1500,
          now: now,
          settings: settings,
          corridor: corridor,
          captured: now.subtract(Duration(milliseconds: age)),
        );
        expect(run(), isNull);
        expect(run(), isNull);
        return run();
      }

      final vehicle = decide(const Corridor(.4, .4, true))!;
      expect(glassesPhrase(vehicle), 6);
      expect(vehicle.distanceMeters, isNull);
      expect(glassesPhrase(decide(const Corridor(0, .6, true))!), 5);
      expect(glassesPhrase(decide(const Corridor(0, .6, false))!), 3);
      expect(glassesPhrase(decide(const Corridor(.5, 0, false), age: 701)!), 3);
      expect(glassesPhrase(decide(const Corridor(.5, 0, false), age: -1)!), 3);
      expect(
        glassesPhrase(
          decide(
            const Corridor(.5, 0, false),
            settings: enabled.copyWith(vehicleAlerts: false),
          )!,
        ),
        3,
      );
      expect(glassesPhrase(decide(null)!), 3);
      expect(
        decide(null, settings: enabled.copyWith(obstacleAlerts: false)),
        isNull,
      );
    },
  );

  test(
    'entry needs consecutive readings, no repeated warning, fresh re-entry waits for cooldown',
    () {
      final fusion = ProximityFusion();
      var now = DateTime(2026);
      PathClearEvent? tick(int? mm) {
        now = now.add(const Duration(milliseconds: 100));
        return fusion.sample(
          mm: mm,
          thresholdMm: 1500,
          now: now,
          settings: enabled,
          corridor: null,
          captured: null,
        );
      }

      for (final mm in [0, 65535, 1500, 1499, null, 1400, 1400]) {
        expect(tick(mm), isNull);
      }
      now = now.add(const Duration(seconds: 1));
      expect(tick(1400), isNull);
      expect(tick(1400), isNull);
      expect(tick(1400), isNotNull);
      for (final mm in [
        1400,
        null,
        1600,
        1400,
        1400,
        1400,
        1751,
        1300,
        1300,
        1300,
      ]) {
        expect(tick(mm), isNull);
      }
      // No queued warning if the second target clears during the cooldown.
      expect(tick(1900), isNull);
      now = now.add(const Duration(seconds: 4));
      expect(tick(1900), isNull);
      expect(tick(1100), isNull);
      expect(tick(1100), isNull);
      expect(tick(1100), isNotNull);
      for (var i = 0; i < 50; i++) {
        expect(tick(1100), isNull);
      }
    },
  );

  testWidgets(
    'preview is silent, phone mode needs fresh inputs and confirmation, stale range releases heartbeat',
    (t) async {
      final b = Bench();
      addTearDown(b.close);
      b.live.update(standalone, enabled);
      b.live.preview(true);
      b.frame();
      b.send();
      await t.pump();
      expect(b.link.writes, isEmpty);
      await b.live.start(PerceptionMode.full);
      await t.pump();
      expect(b.link.writes, [0]);
      for (var i = 0; i < 5; i++) {
        b.send();
      }
      expect(b.link.writes, [0]);
      b.live.update(phone, enabled);
      await t.pump();
      for (var i = 0; i < 7; i++) {
        b.send();
      }
      await t.pump();
      expect(b.link.writes.where((id) => id > 0), [6]);
      expect(b.live.lastClip, contains('vehicle'));
      b.time = b.time.add(const Duration(milliseconds: 1100));
      b.frame();
      b.send(null);
      await t.pump(const Duration(milliseconds: 500));
      expect(b.live.status, contains('valid distance'));
      final count = b.link.writes.length;
      await t.pump(const Duration(seconds: 2));
      expect(b.link.writes, hasLength(count));
      await b.live.stop();
      b.send();
      b.frame();
      await t.pump();
      expect(b.link.writes, hasLength(count));
      expect(b.frames.hasListener, isTrue);
      b.live.preview(false);
      expect(b.frames.hasListener, isFalse);
    },
  );

  testWidgets(
    'stream failure retries, changed IP follows BLE, disconnect and pause cancel retries',
    (t) async {
      final b = Bench();
      addTearDown(b.close);
      b.live.update(phone, enabled);
      await b.live.start(PerceptionMode.full);
      b.send();
      b.frame();
      await t.pump();
      b.frames.addError(StateError('lost stream'));
      expect(b.live.lastClip, isNull);
      expect(b.frames.hasListener, isFalse);
      await t.pump(const Duration(seconds: 1));
      expect(b.urls, hasLength(2));
      b.live.update(const PathClearDeviceState(), enabled);
      expect(b.frames.hasListener, isFalse);
      final count = b.link.writes.length;
      await t.pump(const Duration(seconds: 3));
      expect(b.link.writes, hasLength(count));
      b.link.glassesIp = '192.168.4.2';
      b.live.update(standalone, enabled);
      expect(b.urls.last, 'http://192.168.4.2:81/stream');
      b.send();
      b.frame();
      await t.pump();
      expect(b.link.writes.length, greaterThan(count));
      b.frames.addError(StateError('second loss'));
      await b.live.stop();
      await t.pump(const Duration(seconds: 10));
      expect(b.urls, hasLength(3));
    },
  );

  testWidgets(
    'no clips while write is pending or after late completion, no heartbeat on stale video',
    (t) async {
      final b = Bench();
      addTearDown(b.close);
      b.live.update(phone, enabled);
      await b.live.start(PerceptionMode.full);
      b.frame();
      b.send();
      await t.pump();
      b.time = b.time.add(const Duration(seconds: 2));
      b.send();
      await t.pump(const Duration(milliseconds: 250));
      expect(b.live.status, contains('fresh video'));
      b.link.blocked = Completer<bool>();
      b.frame();
      await t.pump();
      final count = b.link.writes.length;
      for (var i = 0; i < 30; i++) {
        b.send();
      }
      expect(b.link.writes, hasLength(count));
      await b.live.stop();
      b.link.blocked!.complete(true);
      await t.pump();
      expect(b.live.lastClip, isNull);
      expect(b.link.writes.where((id) => id != 0), isEmpty);
    },
  );

  testWidgets(
    'voice, standalone preference and offline sample cannot arm the live link',
    (t) async {
      final b = Bench();
      addTearDown(b.close);
      b.live.update(standalone, enabled.copyWith(voiceEnabled: false));
      expect(b.live.canStart, isFalse);
      b.live.update(
        standalone,
        enabled.copyWith(mode: ProcessingMode.standalone),
      );
      expect(b.live.canStart, isFalse);
      final offline = LivePerceptionController(offline: true);
      expect(
        () => GlassesGuidance(b.link, camera: offline),
        throwsArgumentError,
      );
      offline.dispose();
      expect(b.link.writes, isEmpty);
    },
  );

  testWidgets(
    'Home can start and stop a live test and never duplicates clips as demo speech',
    (t) async {
      final b = Bench();
      final h = CompanionHarness(
        device: b.link,
        perception: b.live,
        settings: enabled,
      );
      await h.controller.load();
      await t.pumpWidget(PathClearCompanionApp(controller: h.controller));
      await t.pumpAndSettle();
      final start = find.text('Start live alerts');
      await t.ensureVisible(start);
      await t.pumpAndSettle();
      await t.tap(start);
      await t.pumpAndSettle();
      expect(b.live.active, isTrue);
      b.frame();
      b.send();
      await t.pump();
      b.send();
      b.send();
      b.send();
      await t.pump();
      expect(b.link.writes.where((id) => id > 0), [6]);
      expect(h.audio.spoken, isEmpty);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump();
      expect(b.live.active, isFalse);
      expect(b.frames.hasListener, isFalse);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(const SizedBox());
      h.controller.dispose();
      h.events.dispose();
      await b.frames.close();
    },
  );
}
