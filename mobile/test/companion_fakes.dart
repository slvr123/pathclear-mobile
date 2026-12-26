import 'dart:async';
import 'package:pathclear/controllers/companion_controller.dart';
import 'package:pathclear/model/companion_settings.dart';
import 'package:pathclear/model/device_state.dart';
import 'package:pathclear/model/pathclear_event.dart';
import 'package:pathclear/services/companion_audio.dart';
import 'package:pathclear/services/companion_device.dart';
import 'package:pathclear/services/companion_store.dart';
import 'package:pathclear/services/perception_service.dart';

class MemoryCompanionStore implements CompanionStore {
  CompanionSettings settings = const CompanionSettings(onboarded: true);
  bool failRead = false, failWrite = false;
  int writes = 0;
  Completer<void>? pendingWrite;
  @override
  Future<CompanionSettings> read() async {
    if (failRead) throw StateError('unreadable');
    return settings;
  }

  @override
  Future<void> write(CompanionSettings value) async {
    writes++;
    await pendingWrite?.future;
    if (failWrite) throw StateError('storage full');
    settings = value;
  }
}

class FakeCompanionAudio implements CompanionAudio {
  final List<String> spoken = [];
  Completer<void>? playback;
  int stops = 0;
  bool fail = false;
  @override
  Future<void> speak(
    String text,
    CompanionSettings settings, {
    bool automatic = false,
  }) async {
    if (fail) throw StateError('audio unavailable');
    spoken.add(text);
    await playback?.future;
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}

class ControlledPerception implements PerceptionService {
  final stream = StreamController<PathClearEvent>.broadcast(sync: true);
  PerceptionMode? startedMode;
  bool failStart = false;
  Completer<void>? pendingStop;
  int starts = 0, stops = 0;
  @override
  bool get isMock => true;
  @override
  Stream<PathClearEvent> get events => stream.stream;
  @override
  Future<void> start(PerceptionMode mode) async {
    if (failStart) throw StateError('not available');
    starts++;
    startedMode = mode;
  }

  @override
  Future<void> stop() async {
    stops++;
    await pendingStop?.future;
    startedMode = null;
  }

  @override
  void dispose() => unawaited(stream.close());
}

class ControlledSync implements SettingsSyncService {
  final completer = Completer<DateTime>();
  @override
  bool get isMock => true;
  @override
  Future<DateTime> synchronize(CompanionSettings settings) => completer.future;
}

class CompanionHarness {
  CompanionHarness({
    CompanionSettings? settings,
    SettingsSyncService? sync,
    PerceptionService? perception,
    DateTime Function()? clock,
    MockDeviceRepository? device,
  }) : device = device ?? MockDeviceRepository() {
    if (settings != null) store.settings = settings;
    controller = CompanionController(
      store: store,
      deviceRepository: this.device,
      demoControls: this.device,
      perception: perception ?? events,
      syncService: sync ?? MockSettingsSyncService(this.device),
      audio: audio,
      now: clock ?? () => time,
    );
  }
  final store = MemoryCompanionStore();
  final MockDeviceRepository device;
  final events = ControlledPerception();
  final audio = FakeCompanionAudio();
  DateTime time = DateTime(2026, 10, 3, 12);
  late final CompanionController controller;
  PathClearEvent event({
    PathClearEventType type = PathClearEventType.obstacle,
    PerceptionSource source = PerceptionSource.phone,
    DateTime? timestamp,
    EventPriority priority = EventPriority.normal,
    EventDirection direction = EventDirection.center,
  }) => PathClearEvent(
    type: type,
    source: source,
    timestamp: timestamp ?? time,
    direction: direction,
    distanceMeters: 1.2,
    priority: priority,
  );
}
