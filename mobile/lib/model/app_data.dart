class AppSettings {
  const AppSettings({
    this.name = '',
    this.onboarded = false,
    this.voiceEnabled = true,
    this.cameraAddress = '',
    this.speechRate = .45,
    this.automaticSummaries = true,
    this.quietWithTalkBack = true,
    this.darkMode = false,
  });
  final String name;
  final bool onboarded;
  final bool voiceEnabled;
  final String cameraAddress;
  final double speechRate;
  final bool automaticSummaries, quietWithTalkBack, darkMode;
  AppSettings copyWith({
    String? name,
    bool? onboarded,
    bool? voiceEnabled,
    String? cameraAddress,
    double? speechRate,
    bool? automaticSummaries,
    bool? quietWithTalkBack,
    bool? darkMode,
  }) => AppSettings(
    name: name ?? this.name,
    onboarded: onboarded ?? this.onboarded,
    voiceEnabled: voiceEnabled ?? this.voiceEnabled,
    cameraAddress: cameraAddress ?? this.cameraAddress,
    speechRate: speechRate ?? this.speechRate,
    automaticSummaries: automaticSummaries ?? this.automaticSummaries,
    quietWithTalkBack: quietWithTalkBack ?? this.quietWithTalkBack,
    darkMode: darkMode ?? this.darkMode,
  );
  Map<String, Object> toJson() => {
    'name': name,
    'onboarded': onboarded,
    'voiceEnabled': voiceEnabled,
    'cameraAddress': cameraAddress,
    'speechRate': speechRate,
    'automaticSummaries': automaticSummaries,
    'quietWithTalkBack': quietWithTalkBack,
    'darkMode': darkMode,
  };
  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    name: json['name'] is String ? json['name'] as String : '',
    onboarded: json['onboarded'] == true,
    voiceEnabled: json['voiceEnabled'] == true,
    cameraAddress: json['cameraAddress'] is String
        ? json['cameraAddress'] as String
        : '',
    speechRate:
        json['speechRate'] is num && (json['speechRate'] as num).isFinite
        ? (json['speechRate'] as num).toDouble().clamp(.25, .75)
        : .45,
    automaticSummaries: json['automaticSummaries'] != false,
    quietWithTalkBack: json['quietWithTalkBack'] != false,
    darkMode: json['darkMode'] == true,
  );
}

class ActivityEntry {
  const ActivityEntry({
    required this.time,
    required this.source,
    required this.inferenceMs,
    required this.labels,
    this.agreement,
  });
  final DateTime time;
  final String source;
  final int inferenceMs;
  final List<String> labels;
  final double? agreement;
  Map<String, Object?> toJson() => {
    'time': time.toIso8601String(),
    'source': source,
    'inferenceMs': inferenceMs,
    'labels': labels,
    'agreement': agreement,
  };
  factory ActivityEntry.fromJson(Map<String, dynamic> json) => ActivityEntry(
    time: DateTime.parse(json['time'] as String),
    source: json['source'] as String,
    inferenceMs: json['inferenceMs'] as int,
    labels: (json['labels'] as List).cast<String>(),
    agreement: (json['agreement'] as num?)?.toDouble(),
  );
}
