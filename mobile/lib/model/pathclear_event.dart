enum PathClearEventType {
  obstacle,
  vehicle,
  person,
  crosswalk,
  pathDirection,
  stairs,
  distance,
  systemStatus,
}

enum EventDirection { left, center, right, unknown }

enum EventPriority { information, normal, urgent }

enum PerceptionSource { phone, standalone, tof }

/// Both future perception pipelines publish this contract, rather than UI text.
class PathClearEvent {
  const PathClearEvent({
    required this.type,
    required this.source,
    required this.timestamp,
    this.direction = EventDirection.unknown,
    this.distanceMeters,
    this.priority = EventPriority.normal,
    this.confidence,
  });
  final PathClearEventType type;
  final EventDirection direction;
  final double? distanceMeters;
  final EventPriority priority;
  final double? confidence;
  final PerceptionSource source;
  final DateTime timestamp;
}
