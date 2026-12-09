import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../model/app_data.dart';

abstract interface class LocalStore {
  Future<({AppSettings settings, List<ActivityEntry> activity})> read();
  Future<void> write(AppSettings settings, List<ActivityEntry> activity);
}

class PreferencesStore implements LocalStore {
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();
  static const _key = 'pathclear.local.v1';
  @override
  Future<({AppSettings settings, List<ActivityEntry> activity})> read() async {
    final raw = await _preferences.getString(_key);
    if (raw == null) {
      return (settings: const AppSettings(), activity: <ActivityEntry>[]);
    }
    final json = jsonDecode(raw) as Map<String, dynamic>;
    if (json['version'] != 1) {
      throw const FormatException('Unsupported saved profile version.');
    }
    return (
      settings: AppSettings.fromJson(json['settings'] as Map<String, dynamic>),
      activity: (json['activity'] as List)
          .map((value) => ActivityEntry.fromJson(value as Map<String, dynamic>))
          .take(100)
          .toList(),
    );
  }

  @override
  Future<void> write(AppSettings settings, List<ActivityEntry> activity) =>
      _preferences.setString(
        _key,
        jsonEncode({
          'version': 1,
          'settings': settings.toJson(),
          'activity': activity
              .take(100)
              .map((entry) => entry.toJson())
              .toList(),
        }),
      );
}
