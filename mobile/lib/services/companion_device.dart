import 'dart:async';
import '../model/device_state.dart';
import '../model/companion_settings.dart';

abstract interface class PathClearDeviceRepository {
  bool get isMock;
  Stream<PathClearDeviceState> get states;
  Future<PathClearDeviceState> read();
  Future<void> requestMode(ProcessingMode mode);
  Future<void> reconnect();
  Future<String> testDevice();
  void dispose();
}

enum DemoScenario {
  connected(
    'Phone available',
    'Connected glasses with both mock pipelines ready.',
  ),
  standalone(
    'Phone processing unavailable',
    'Linked glasses use mock standalone processing.',
  ),
  disconnected(
    'Glasses disconnected',
    'No live status is available to the phone.',
  ),
  sensorUnavailable(
    'Distance sensor unavailable',
    'Guidance cannot start until the sensor is ready.',
  );

  const DemoScenario(this.label, this.description);
  final String label, description;
}

abstract interface class DemoDeviceControls {
  DemoScenario get scenario;
  void selectScenario(DemoScenario scenario);
}

class MockDeviceRepository
    implements PathClearDeviceRepository, DemoDeviceControls {
  final _states = StreamController<PathClearDeviceState>.broadcast(sync: true);
  ProcessingMode _preference = ProcessingMode.automatic;
  int? _batteryLevel = 78;
  @override
  DemoScenario scenario = DemoScenario.connected;
  @override
  bool get isMock => true;
  @override
  Stream<PathClearDeviceState> get states => _states.stream;

  PathClearDeviceState get _state {
    if (scenario == DemoScenario.disconnected) {
      return const PathClearDeviceState();
    }
    final state = PathClearDeviceState(
      connected: true,
      batteryLevel: _batteryLevel,
      cameraReady: true,
      tofReady: scenario != DemoScenario.sensorUnavailable,
      standaloneAIReady: true,
      phoneModelReady: scenario != DemoScenario.standalone,
    );
    return state.withMode(state.resolve(_preference));
  }

  @override
  Future<PathClearDeviceState> read() async => _state;
  @override
  void selectScenario(DemoScenario value) {
    scenario = value;
    _states.add(_state);
  }

  void setBatteryLevel(int? level) {
    _batteryLevel = level;
    _states.add(_state);
  }

  @override
  Future<void> requestMode(ProcessingMode mode) async {
    _preference = mode;
    _states.add(_state);
  }

  @override
  Future<void> reconnect() async => selectScenario(DemoScenario.connected);
  @override
  Future<String> testDevice() async => _state.resolve(_preference) == null
      ? 'Demo check: a connection, sensor, or selected processing mode is unavailable.'
      : 'Demo check passed: simulated camera, distance sensor, and processing are ready. No hardware was tested.';
  @override
  void dispose() => unawaited(_states.close());
}

abstract interface class SettingsSyncService {
  bool get isMock;
  Future<DateTime> synchronize(CompanionSettings settings);
}

class MockSettingsSyncService implements SettingsSyncService {
  MockSettingsSyncService(this.device);
  final PathClearDeviceRepository device;
  Map<String, Object>? lastPayload;
  @override
  bool get isMock => true;
  @override
  Future<DateTime> synchronize(CompanionSettings settings) async {
    if (!(await device.read()).connected) {
      throw StateError('Glasses disconnected.');
    }
    lastPayload = Map.unmodifiable(settings.devicePayload);
    return DateTime.now();
  }
}
