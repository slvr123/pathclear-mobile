import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../model/companion_settings.dart';
import 'local_store.dart';

abstract interface class CompanionStore {
  Future<CompanionSettings> read();
  Future<void> write(CompanionSettings settings);
}

class CompanionPreferencesStore implements CompanionStore {
  CompanionPreferencesStore({LocalStore? legacyStore})
    : _legacyStore = legacyStore ?? PreferencesStore();
  final LocalStore _legacyStore;
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();
  static const key = 'pathclear.companion.v1';

  @override
  Future<CompanionSettings> read() async {
    final raw = await _preferences.getString(key);
    if (raw == null) {
      final legacy = await _legacyStore.read();
      return CompanionSettings(
        darkMode: legacy.settings.darkMode,
        speechRate: legacy.settings.speechRate,
        quietWithTalkBack: legacy.settings.quietWithTalkBack,
      );
    }
    final json = jsonDecode(raw) as Map<String, dynamic>;
    if (json['version'] != 1) {
      throw const FormatException('Unsupported companion settings version.');
    }
    return CompanionSettings.fromJson(json['settings'] as Map<String, dynamic>);
  }

  @override
  Future<void> write(CompanionSettings settings) => _preferences.setString(
    key,
    jsonEncode({'version': 1, 'settings': settings.toJson()}),
  );
}
