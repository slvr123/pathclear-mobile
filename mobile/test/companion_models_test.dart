import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/model/companion_settings.dart';
import 'package:pathclear/model/pathclear_event.dart';
import 'package:pathclear/services/guidance_engine.dart';

void main() {
  final time = DateTime(2026, 10, 3);
  final engine = GuidanceEngine();
  PathClearEvent event({
    PathClearEventType type = PathClearEventType.obstacle,
    EventDirection direction = EventDirection.center,
    double? distance = 1.2,
    double? confidence,
    DateTime? timestamp,
  }) => PathClearEvent(
    type: type,
    direction: direction,
    source: PerceptionSource.standalone,
    timestamp: timestamp ?? time,
    distanceMeters: distance,
    confidence: confidence,
  );
  test(
    'settings roundtrip and profiles preserve local appearance and speech',
    () {
      final settings = const CompanionSettings(
        darkMode: true,
        voiceEnabled: true,
      ).withProfile(GuidanceProfile.detailed);
      expect(
        CompanionSettings.fromJson(settings.toJson()).toJson(),
        settings.toJson(),
      );
      expect(settings.darkMode, true);
      expect(settings.voiceEnabled, true);
      expect(settings.personAlerts, true);
      expect(
        settings.withProfile(GuidanceProfile.minimal).distanceAnnouncements,
        false,
      );
      expect(settings.devicePayload.containsKey('darkMode'), false);
      expect(
        CompanionSettings.fromJson({
          'mode': 'unknown',
          'speechRate': 99,
        }).speechRate,
        .75,
      );
    },
  );
  test(
    'direction and detail change guidance without navigation safety claims',
    () {
      expect(
        engine.message(
          event(),
          const CompanionSettings(detail: GuidanceDetail.minimal),
          time,
        ),
        'Obstacle ahead.',
      );
      expect(
        engine.message(
          event(
            type: PathClearEventType.vehicle,
            direction: EventDirection.right,
            distance: null,
          ),
          const CompanionSettings(),
          time,
        ),
        'Vehicle on your right.',
      );
      expect(
        engine.message(
          event(type: PathClearEventType.crosswalk),
          const CompanionSettings(crosswalkGuidance: true),
          time,
        ),
        contains('Crosswalk reported ahead'),
      );
      expect(
        engine.message(
          event(),
          const CompanionSettings(detail: GuidanceDetail.detailed),
          time,
        ),
        contains('glasses processing'),
      );
    },
  );
  test(
    'freshness, invalid telemetry, distance preferences and categories are enforced',
    () {
      const settings = CompanionSettings();
      for (final distance in [-1.0, 0.0, double.nan, double.infinity, 4.0]) {
        expect(engine.message(event(distance: distance), settings, time), null);
      }
      expect(
        engine.message(
          event(distance: 2.5),
          const CompanionSettings(warningDistance: WarningDistance.early),
          time,
        ),
        isNotNull,
      );
      expect(
        engine.message(event(type: PathClearEventType.person), settings, time),
        null,
      );
      expect(
        engine.message(event(confidence: double.nan), settings, time),
        null,
      );
      expect(
        engine.message(
          event(timestamp: time.add(const Duration(seconds: 3))),
          settings,
          time,
        ),
        null,
      );
      expect(
        engine.message(
          event(timestamp: time.subtract(const Duration(seconds: 6))),
          settings,
          time,
        ),
        null,
      );
    },
  );
}
