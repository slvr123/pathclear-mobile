import '../model/companion_settings.dart';
import '../model/pathclear_event.dart';

class GuidanceEngine {
  String? message(
    PathClearEvent event,
    CompanionSettings settings,
    DateTime now,
  ) {
    final age = now.difference(event.timestamp);
    if (age > const Duration(seconds: 5) ||
        age < const Duration(seconds: -2) ||
        !settings.allows(event.type)) {
      return null;
    }
    final distance = event.distanceMeters;
    if (distance != null && (!distance.isFinite || distance <= 0)) return null;
    if (event.confidence != null &&
        (!event.confidence!.isFinite ||
            event.confidence! < 0 ||
            event.confidence! > 1)) {
      return null;
    }
    if (event.type == PathClearEventType.obstacle &&
        distance != null &&
        distance > settings.warningDistance.meters) {
      return null;
    }

    final direction = switch (event.direction) {
      EventDirection.left => 'on your left',
      EventDirection.center => 'ahead',
      EventDirection.right => 'on your right',
      EventDirection.unknown => 'nearby',
    };
    final base = switch (event.type) {
      PathClearEventType.obstacle => 'Obstacle $direction.',
      PathClearEventType.vehicle => 'Vehicle $direction.',
      PathClearEventType.person => 'Person $direction.',
      PathClearEventType.crosswalk => 'Crosswalk reported $direction.',
      PathClearEventType.pathDirection => 'Path reported $direction.',
      PathClearEventType.stairs => 'Stairs reported $direction.',
      PathClearEventType.distance =>
        distance == null ? null : 'Object $direction.',
      PathClearEventType.systemStatus => 'Device status changed.',
    };
    if (base == null) return null;
    final parts = [base];
    if (settings.distanceAnnouncements &&
        distance != null &&
        (settings.detail != GuidanceDetail.minimal ||
            event.type == PathClearEventType.distance)) {
      parts.add('About ${distance.toStringAsFixed(1)} meters away.');
    }
    if (settings.detail == GuidanceDetail.detailed) {
      parts.add(switch (event.source) {
        PerceptionSource.phone => 'Reported by phone processing.',
        PerceptionSource.standalone => 'Reported by glasses processing.',
        PerceptionSource.tof => 'Reported by the distance sensor.',
      });
    }
    return parts.join(' ');
  }
}
