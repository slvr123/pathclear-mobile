import 'dart:async';
import '../model/device_state.dart';
import '../model/pathclear_event.dart';

abstract interface class PerceptionService {
  bool get isMock;
  Stream<PathClearEvent> get events;
  Future<void> start(PerceptionMode mode);
  Future<void> stop();
  void dispose();
}

/// Scripted examples only. No camera, model, or distance sensor is accessed.
class MockPerceptionService implements PerceptionService {
  final _events = StreamController<PathClearEvent>.broadcast(sync: true);
  Timer? _timer;
  int _index = 0;
  @override
  bool get isMock => true;
  @override
  Stream<PathClearEvent> get events => _events.stream;
  void _emit(PerceptionMode mode) {
    const types = [
      PathClearEventType.obstacle,
      PathClearEventType.vehicle,
      PathClearEventType.person,
      PathClearEventType.crosswalk,
      PathClearEventType.pathDirection,
    ];
    final index = _index++ % types.length;
    _events.add(
      PathClearEvent(
        type: types[index],
        direction: index == 1 ? EventDirection.right : EventDirection.center,
        distanceMeters: index == 0 ? 1.2 : null,
        // The vehicle example demonstrates urgent events bypassing alert spacing.
        priority: index == 1 ? EventPriority.urgent : EventPriority.normal,
        source: mode == PerceptionMode.full
            ? PerceptionSource.phone
            : PerceptionSource.standalone,
        timestamp: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> start(PerceptionMode mode) async {
    await stop();
    _index = 0;
    _emit(mode);
    _timer = Timer.periodic(const Duration(seconds: 6), (_) => _emit(mode));
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_events.close());
  }
}
