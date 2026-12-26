import 'device_state.dart';
import 'pathclear_event.dart';

enum GuidanceProfile {
  minimal('Minimal Alerts'),
  balanced('Balanced'),
  detailed('Detailed'),
  custom('Custom');

  const GuidanceProfile(this.label);
  final String label;
}

enum GuidanceDetail {
  minimal('Minimal'),
  standard('Standard'),
  detailed('Detailed');

  const GuidanceDetail(this.label);
  final String label;
}

enum AlertFrequency {
  lessOften('Less often', 15),
  balanced('Balanced', 8),
  moreOften('More often', 3);

  const AlertFrequency(this.label, this.gapSeconds);
  final String label;
  final int gapSeconds;
}

enum WarningDistance {
  early('Earlier warnings', 3),
  balanced('Balanced warnings', 2),
  close('Closer warnings', 1);

  const WarningDistance(this.label, this.meters);
  final String label;
  final double meters;
}

T _enumValue<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.where((value) => value.name == name).firstOrNull ?? fallback;

class CompanionSettings {
  const CompanionSettings({
    this.onboarded = false,
    this.mode = ProcessingMode.automatic,
    this.profile = GuidanceProfile.balanced,
    this.detail = GuidanceDetail.standard,
    this.frequency = AlertFrequency.balanced,
    this.warningDistance = WarningDistance.balanced,
    this.obstacleAlerts = true,
    this.vehicleAlerts = true,
    this.personAlerts = false,
    this.crosswalkGuidance = false,
    this.pathGuidance = false,
    this.distanceAnnouncements = true,
    this.voiceEnabled = false,
    this.phoneSpeaker = true,
    this.quietWithTalkBack = true,
    this.speechRate = .45,
    this.darkMode = false,
    this.filipino = false,
    this.largeControls = false,
    this.haptics = true,
    this.saveReports = true,
  });
  final bool onboarded, obstacleAlerts, vehicleAlerts, personAlerts;
  final bool crosswalkGuidance, pathGuidance, distanceAnnouncements;
  final bool voiceEnabled, phoneSpeaker, quietWithTalkBack, darkMode;
  final bool filipino, largeControls, haptics, saveReports;
  String tr(String english, String tagalog) => filipino ? tagalog : english;
  final double speechRate;
  final ProcessingMode mode;
  final GuidanceProfile profile;
  final GuidanceDetail detail;
  final AlertFrequency frequency;
  final WarningDistance warningDistance;

  bool allows(PathClearEventType type) => switch (type) {
    PathClearEventType.obstacle || PathClearEventType.stairs => obstacleAlerts,
    PathClearEventType.vehicle => vehicleAlerts,
    PathClearEventType.person => personAlerts,
    PathClearEventType.crosswalk => crosswalkGuidance,
    PathClearEventType.pathDirection => pathGuidance,
    PathClearEventType.distance => distanceAnnouncements,
    PathClearEventType.systemStatus => true,
  };

  CompanionSettings copyWith({
    bool? onboarded,
    ProcessingMode? mode,
    GuidanceProfile? profile,
    GuidanceDetail? detail,
    AlertFrequency? frequency,
    WarningDistance? warningDistance,
    bool? obstacleAlerts,
    bool? vehicleAlerts,
    bool? personAlerts,
    bool? crosswalkGuidance,
    bool? pathGuidance,
    bool? distanceAnnouncements,
    bool? voiceEnabled,
    bool? phoneSpeaker,
    bool? quietWithTalkBack,
    double? speechRate,
    bool? darkMode,
    bool? filipino,
    bool? largeControls,
    bool? haptics,
    bool? saveReports,
  }) => CompanionSettings(
    onboarded: onboarded ?? this.onboarded,
    mode: mode ?? this.mode,
    profile: profile ?? this.profile,
    detail: detail ?? this.detail,
    frequency: frequency ?? this.frequency,
    warningDistance: warningDistance ?? this.warningDistance,
    obstacleAlerts: obstacleAlerts ?? this.obstacleAlerts,
    vehicleAlerts: vehicleAlerts ?? this.vehicleAlerts,
    personAlerts: personAlerts ?? this.personAlerts,
    crosswalkGuidance: crosswalkGuidance ?? this.crosswalkGuidance,
    pathGuidance: pathGuidance ?? this.pathGuidance,
    distanceAnnouncements: distanceAnnouncements ?? this.distanceAnnouncements,
    voiceEnabled: voiceEnabled ?? this.voiceEnabled,
    phoneSpeaker: phoneSpeaker ?? this.phoneSpeaker,
    quietWithTalkBack: quietWithTalkBack ?? this.quietWithTalkBack,
    speechRate: speechRate ?? this.speechRate,
    darkMode: darkMode ?? this.darkMode,
    filipino: filipino ?? this.filipino,
    largeControls: largeControls ?? this.largeControls,
    haptics: haptics ?? this.haptics,
    saveReports: saveReports ?? this.saveReports,
  );

  CompanionSettings withProfile(GuidanceProfile value) => switch (value) {
    GuidanceProfile.minimal => copyWith(
      profile: value,
      detail: GuidanceDetail.minimal,
      frequency: AlertFrequency.lessOften,
      warningDistance: WarningDistance.balanced,
      obstacleAlerts: true,
      vehicleAlerts: true,
      personAlerts: false,
      crosswalkGuidance: false,
      pathGuidance: false,
      distanceAnnouncements: false,
    ),
    GuidanceProfile.balanced => copyWith(
      profile: value,
      detail: GuidanceDetail.standard,
      frequency: AlertFrequency.balanced,
      warningDistance: WarningDistance.balanced,
      obstacleAlerts: true,
      vehicleAlerts: true,
      personAlerts: false,
      crosswalkGuidance: false,
      pathGuidance: false,
      distanceAnnouncements: true,
    ),
    GuidanceProfile.detailed => copyWith(
      profile: value,
      detail: GuidanceDetail.detailed,
      frequency: AlertFrequency.moreOften,
      warningDistance: WarningDistance.early,
      obstacleAlerts: true,
      vehicleAlerts: true,
      personAlerts: true,
      crosswalkGuidance: true,
      pathGuidance: true,
      distanceAnnouncements: true,
    ),
    GuidanceProfile.custom => copyWith(profile: value),
  };

  // Only device-relevant preferences belong in the eventual wire payload.
  Map<String, Object> get devicePayload => {
    'version': 1,
    'mode': mode.name,
    'profile': profile.name,
    'detail': detail.name,
    'frequency': frequency.name,
    'warningDistance': warningDistance.name,
    'obstacleAlerts': obstacleAlerts,
    'vehicleAlerts': vehicleAlerts,
    'personAlerts': personAlerts,
    'crosswalkGuidance': crosswalkGuidance,
    'pathGuidance': pathGuidance,
    'distanceAnnouncements': distanceAnnouncements,
    'voiceEnabled': voiceEnabled,
    'speechRate': speechRate,
  };

  Map<String, Object> toJson() => {
    ...devicePayload,
    'onboarded': onboarded,
    'darkMode': darkMode,
    'filipino': filipino,
    'largeControls': largeControls,
    'haptics': haptics,
    'saveReports': saveReports,
    'phoneSpeaker': phoneSpeaker,
    'quietWithTalkBack': quietWithTalkBack,
  };

  factory CompanionSettings.fromJson(Map<String, dynamic> json) =>
      CompanionSettings(
        onboarded: json['onboarded'] == true,
        mode: _enumValue(
          ProcessingMode.values,
          json['mode'],
          ProcessingMode.automatic,
        ),
        profile: _enumValue(
          GuidanceProfile.values,
          json['profile'],
          GuidanceProfile.balanced,
        ),
        detail: _enumValue(
          GuidanceDetail.values,
          json['detail'],
          GuidanceDetail.standard,
        ),
        frequency: _enumValue(
          AlertFrequency.values,
          json['frequency'],
          AlertFrequency.balanced,
        ),
        warningDistance: _enumValue(
          WarningDistance.values,
          json['warningDistance'],
          WarningDistance.balanced,
        ),
        obstacleAlerts: json['obstacleAlerts'] != false,
        vehicleAlerts: json['vehicleAlerts'] != false,
        personAlerts: json['personAlerts'] == true,
        crosswalkGuidance: json['crosswalkGuidance'] == true,
        pathGuidance: json['pathGuidance'] == true,
        distanceAnnouncements: json['distanceAnnouncements'] != false,
        voiceEnabled: json['voiceEnabled'] == true,
        phoneSpeaker: json['phoneSpeaker'] != false,
        quietWithTalkBack: json['quietWithTalkBack'] != false,
        speechRate:
            json['speechRate'] is num && (json['speechRate'] as num).isFinite
            ? (json['speechRate'] as num).toDouble().clamp(.25, .75)
            : .45,
        darkMode: json['darkMode'] == true,
        filipino: json['filipino'] == true,
        largeControls: json['largeControls'] == true,
        haptics: json['haptics'] != false,
        saveReports: json['saveReports'] != false,
      );
}
