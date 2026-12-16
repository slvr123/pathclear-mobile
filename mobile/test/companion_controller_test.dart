import 'package:pathclear/services/glasses_ble.dart';
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/model/companion_settings.dart';
import 'package:pathclear/model/device_state.dart';
import 'package:pathclear/model/pathclear_event.dart';
import 'package:pathclear/services/companion_device.dart';
import 'companion_fakes.dart';

void main() {
  test('a pending stop blocks starting another perception session', () async {
    final h = CompanionHarness();
    addTearDown(h.controller.dispose);
    await h.controller.load();
    await h.controller.startGuidance();
    h.events.pendingStop = Completer<void>();
    final stopping = h.controller.stopGuidance();
    expect(h.controller.busy, true);
    await h.controller.startGuidance();
    expect(h.events.starts, 1);
    h.events.pendingStop!.complete();
    await stopping;
    expect(h.controller.busy, false);
    await h.controller.startGuidance();
    expect(h.events.starts, 2);
  });
  test(
    'automatic selects full, falls back to standalone, and cannot invent disconnected status',
    () async {
      final h = CompanionHarness();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      expect(h.controller.effectiveMode, PerceptionMode.full);
      h.controller.selectScenario(DemoScenario.standalone);
      expect(h.controller.effectiveMode, PerceptionMode.standalone);
      expect(h.controller.device.phoneModelReady, false);
      h.controller.selectScenario(DemoScenario.disconnected);
      expect(h.controller.ready, false);
      expect(h.controller.effectiveMode, null);
      expect(h.controller.device.batteryLevel, null);
      await h.controller.startGuidance();
      expect(h.events.starts, 0);
      await h.controller.reconnect();
      expect(h.controller.effectiveMode, PerceptionMode.full);
    },
  );

  test(
    'explicit full does not silently switch to standalone; sensor failures block guidance',
    () async {
      final h = CompanionHarness();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      await h.controller.saveSettings(
        h.controller.settings.copyWith(mode: ProcessingMode.full),
      );
      h.controller.selectScenario(DemoScenario.standalone);
      expect(h.controller.ready, false);
      await h.controller.saveSettings(
        h.controller.settings.copyWith(mode: ProcessingMode.standalone),
      );
      expect(h.controller.effectiveMode, PerceptionMode.standalone);
      h.controller.selectScenario(DemoScenario.sensorUnavailable);
      expect(h.controller.ready, false);
      expect(h.controller.readiness, 'Distance sensor unavailable');
    },
  );

  test(
    'device transition pauses a running demo and ignores subsequent events',
    () async {
      final h = CompanionHarness();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      await h.controller.startGuidance();
      h.events.stream.add(h.event());
      expect(h.controller.lastGuidance, contains('Obstacle ahead'));
      h.controller.selectScenario(DemoScenario.standalone);
      expect(h.controller.guidanceRunning, false);
      h.events.stream.add(h.event(type: PathClearEventType.vehicle));
      expect(h.controller.lastGuidance, contains('Obstacle ahead'));
      await Future<void>.delayed(Duration.zero);
      await h.controller.startGuidance();
      expect(h.events.startedMode, PerceptionMode.standalone);
    },
  );

  test(
    'corrupt storage is never overwritten and a failed write retains prior preferences',
    () async {
      final h = CompanionHarness();
      addTearDown(h.controller.dispose);
      h.store.failRead = true;
      await h.controller.load();
      expect(h.controller.storageReady, false);
      expect(await h.controller.saveSettings(const CompanionSettings()), false);
      expect(h.store.writes, 0);
      h.store.failRead = false;
      await h.controller.load();
      h.store.failWrite = true;
      expect(
        await h.controller.saveSettings(
          h.controller.settings.copyWith(darkMode: true),
        ),
        false,
      );
      expect(h.controller.settings.darkMode, false);
      expect(h.controller.error, isNotNull);
    },
  );

  test(
    'saving is guarded and stored settings reload in a new controller',
    () async {
      final h = CompanionHarness();
      await h.controller.load();
      final snapshot = h.controller.settings
          .withProfile(GuidanceProfile.detailed)
          .copyWith(mode: ProcessingMode.standalone);
      await h.controller.saveSettings(snapshot);
      final saved = h.store.settings.toJson();
      h.controller.dispose();
      final restored = CompanionHarness(
        settings: CompanionSettings.fromJson(saved),
      );
      addTearDown(restored.controller.dispose);
      await restored.controller.load();
      expect(restored.controller.settings.profile, GuidanceProfile.detailed);
      expect(restored.controller.settings.personAlerts, true);
      expect(restored.controller.effectiveMode, PerceptionMode.standalone);
    },
  );

  test(
    'sync snapshot becomes pending only for device preferences and resets on disconnect',
    () async {
      final h = CompanionHarness();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      expect(h.controller.settingsPending, true);
      await h.controller.synchronize();
      expect(h.controller.settingsPending, false);
      expect(h.controller.device.lastSync, isNotNull);
      expect(h.controller.notice, contains('not sent to glasses'));
      await h.controller.saveSettings(
        h.controller.settings.copyWith(darkMode: true),
      );
      expect(h.controller.settingsPending, false);
      await h.controller.saveSettings(
        h.controller.settings.copyWith(vehicleAlerts: false),
      );
      expect(h.controller.settingsPending, true);
      h.controller.selectScenario(DemoScenario.disconnected);
      expect(h.controller.device.lastSync, null);
      await h.controller.synchronize();
      expect(h.controller.device.lastSync, null);
    },
  );

  test(
    'connection changes during sync cannot produce a false acknowledgment',
    () async {
      final sync = ControlledSync();
      final harness = CompanionHarness(sync: sync);
      addTearDown(harness.controller.dispose);
      await harness.controller.load();
      final pending = harness.controller.synchronize();
      harness.device.selectScenario(DemoScenario.disconnected);
      harness.device.selectScenario(DemoScenario.connected);
      sync.completer.complete(DateTime(2026, 10, 3));
      await pending;
      expect(harness.controller.settingsPending, true);
      expect(harness.controller.device.lastSync, null);
      expect(harness.controller.error, isNotNull);
    },
  );

  test(
    'stale, wrong-source and disabled events are suppressed; urgent events bypass spacing',
    () async {
      final h = CompanionHarness(
        settings: const CompanionSettings(onboarded: true, voiceEnabled: true),
      );
      addTearDown(h.controller.dispose);
      await h.controller.load();
      await h.controller.startGuidance();
      h.events.stream.add(
        h.event(timestamp: h.time.subtract(const Duration(seconds: 6))),
      );
      h.events.stream.add(h.event(source: PerceptionSource.standalone));
      h.events.stream.add(h.event(type: PathClearEventType.person));
      expect(h.controller.lastGuidance, null);
      h.events.stream.add(h.event());
      await Future<void>.delayed(Duration.zero);
      expect(h.audio.spoken.single, startsWith('Demo. Obstacle ahead'));
      h.time = h.time.add(const Duration(seconds: 1));
      h.events.stream.add(h.event(type: PathClearEventType.vehicle));
      expect(h.controller.lastGuidance, contains('Obstacle'));
      h.events.stream.add(
        h.event(
          type: PathClearEventType.vehicle,
          priority: EventPriority.urgent,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(h.controller.lastGuidance, contains('Vehicle'));
      h.time = h.time.add(const Duration(seconds: 6));
      await h.controller.repeatGuidance();
      expect(h.controller.notice, contains('No fresh'));
    },
  );

  test(
    'start and speech failures surface messages, not readiness claims',
    () async {
      final h = CompanionHarness();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      h.events.failStart = true;
      await h.controller.startGuidance();
      expect(h.controller.guidanceRunning, false);
      expect(h.controller.error, contains('Could not start'));
      h.audio.fail = true;
      await h.controller.testSpeech();
      expect(h.controller.error, contains('Speech unavailable'));
    },
  );

  test(
    'events with a clip play on the glasses instead of phone speech',
    () async {
      final glasses = _GlassesDevice();
      final h = CompanionHarness(
        settings: const CompanionSettings(onboarded: true, voiceEnabled: true),
        device: glasses,
      );
      addTearDown(h.controller.dispose);
      await h.controller.load();
      await h.controller.startGuidance();
      h.events.stream.add(h.event(direction: EventDirection.left));
      await Future<void>.delayed(Duration.zero);
      expect(glasses.played, [10]);
      expect(h.audio.spoken, isEmpty);
      // No clip for an unknown direction, so the phone speaks it.
      h.events.stream.add(
        h.event(
          direction: EventDirection.unknown,
          priority: EventPriority.urgent,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(glasses.played, [10]);
      expect(h.audio.spoken.single, startsWith('Demo. Obstacle nearby'));
    },
  );
}

class _GlassesDevice extends MockDeviceRepository implements GlassesPhrases {
  final played = <int>[];
  @override
  bool playPhrase(int id) {
    played.add(id);
    return true;
  }
}
