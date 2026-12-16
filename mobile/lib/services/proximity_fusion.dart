import '../model/companion_settings.dart';
import '../model/pathclear_event.dart';
import '../model/segmentation.dart';

/// Bench thresholds, pending calibration on the mounted camera.
class FusionConfig {
  const FusionConfig({
    this.visionAge = const Duration(milliseconds: 700),
    this.confirmations = 3,
    this.exitMarginMm = 250,
    this.minimumCoverage = .18,
  });
  final Duration visionAge;
  final int confirmations, exitMarginMm;
  final double minimumCoverage;
}

/// A mask describes regions, not individual objects or their distances.
/// Sample the central third at mid-height. A person must span all three
/// parts of this corridor before we use the more specific clip.
class Corridor {
  const Corridor(this.vehicle, this.person, this.spansPath);
  final double vehicle, person;
  final bool spansPath;

  factory Corridor.from(Analysis result) {
    final w = result.width, h = result.height;
    if (w < 9 || h < 4 || result.mask.length != w * h) {
      return const Corridor(0, 0, false);
    }
    final left = w ~/ 3, right = w - left;
    final bands = [0, 0, 0];
    var total = 0, vehicles = 0, people = 0;
    for (var y = h ~/ 3; y < h * 3 ~/ 4; y += 2) {
      for (var x = left; x < right; x += 2) {
        total++;
        final id = result.mask[y * w + x];
        if (id == 3) vehicles++;
        if (id == 2) {
          people++;
          bands[(x - left) * 3 ~/ (right - left)]++;
        }
      }
    }
    return Corridor(
      vehicles / total,
      people / total,
      bands.every((count) => count >= total * .05),
    );
  }
}

class ProximityFusion {
  ProximityFusion({this.config = const FusionConfig()});
  final FusionConfig config;
  int _inside = 0;
  bool _announced = false;
  DateTime? _lastAlert, _previousPacket;
  String reason = 'Waiting for distance';

  void reset() {
    _inside = 0;
    _announced = false;
    _previousPacket = null;
    reason = 'Waiting for distance';
    // Preserve clip spacing across rapid restarts and mode changes.
  }

  PathClearEvent? sample({
    required int? mm,
    required int thresholdMm,
    required DateTime now,
    required CompanionSettings settings,
    required Corridor? corridor,
    required DateTime? captured,
  }) {
    final previous = _previousPacket;
    _previousPacket = now;
    if (previous != null &&
        (now.isBefore(previous) ||
            now.difference(previous) > const Duration(milliseconds: 400))) {
      _inside = 0;
    }
    if (mm == null ||
        mm <= 0 ||
        mm > 4000 ||
        thresholdMm < 300 ||
        thresholdMm > 3500 ||
        !settings.obstacleAlerts) {
      _inside = 0;
      reason = 'No usable range';
      return null;
    }
    if (mm >= thresholdMm) {
      _inside = 0;
      if (mm > thresholdMm + config.exitMarginMm) _announced = false;
      reason = 'Outside warning threshold';
      return null;
    }
    if (_announced) {
      reason = 'Already warned for this entry';
      return null;
    }
    if (++_inside < config.confirmations) {
      reason = 'Confirming proximity';
      return null;
    }
    if (_lastAlert case final last?
        when now.difference(last) <
            Duration(seconds: settings.frequency.gapSeconds)) {
      reason = 'Waiting for clip spacing';
      return null;
    }

    // A weak or stale mask must never cancel a confirmed proximity warning.
    var type = PathClearEventType.obstacle;
    final age = captured == null ? null : now.difference(captured);
    if (corridor != null &&
        age != null &&
        !age.isNegative &&
        age <= config.visionAge) {
      if (settings.vehicleAlerts &&
          corridor.vehicle >= config.minimumCoverage) {
        type = PathClearEventType.vehicle;
      } else if (settings.personAlerts &&
          corridor.spansPath &&
          corridor.person >= config.minimumCoverage) {
        type = PathClearEventType.person;
      }
    }
    reason = type == PathClearEventType.obstacle
        ? 'Confirmed forward range'
        : 'Forward range and center mask';
    _lastAlert = now;
    _announced = true;
    return PathClearEvent(
      type: type,
      direction: EventDirection.center,
      source: type == PathClearEventType.obstacle
          ? PerceptionSource.tof
          : PerceptionSource.phone,
      priority: EventPriority.urgent,
      timestamp: now,
    );
  }
}
