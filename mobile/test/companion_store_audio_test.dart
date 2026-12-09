import 'dart:convert';
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:pathclear/model/app_data.dart';
import 'package:pathclear/model/companion_settings.dart';
import 'package:pathclear/services/companion_audio.dart';
import 'package:pathclear/services/companion_store.dart';
import 'fakes.dart';

class TalkBackPlatform extends FakeDevicePlatform {
  bool talkBack = true;
  @override
  Future<Map<String, dynamic>> status() async => {
    ...await super.status(),
    'talkBack': talkBack,
  };
}

class DelayedStatusPlatform extends FakeDevicePlatform {
  final pending = Completer<Map<String, dynamic>>();
  @override
  Future<Map<String, dynamic>> status() => pending.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  test(
    'first companion launch migrates appearance, leaves legacy settings and history untouched',
    () async {
      final legacy = MemoryStore()
        ..settings = const AppSettings(darkMode: true, speechRate: .65);
      final store = CompanionPreferencesStore(legacyStore: legacy);
      final first = await store.read();
      expect(first.darkMode, true);
      expect(first.speechRate, .65);
      expect(first.voiceEnabled, false);
      await store.write(first.withProfile(GuidanceProfile.detailed));
      final reopened = CompanionPreferencesStore(legacyStore: legacy);
      expect((await reopened.read()).profile, GuidanceProfile.detailed);
      expect(legacy.writes, 0);
      expect(legacy.settings.darkMode, true);
    },
  );
  test(
    'unsupported or corrupted saved data is rejected without overwriting it',
    () async {
      final preferences = SharedPreferencesAsync();
      for (final raw in [
        'not json',
        jsonEncode({'version': 7}),
      ]) {
        await preferences.setString(CompanionPreferencesStore.key, raw);
        await expectLater(
          CompanionPreferencesStore(legacyStore: MemoryStore()).read(),
          throwsA(anything),
        );
        expect(await preferences.getString(CompanionPreferencesStore.key), raw);
      }
    },
  );
  test(
    'automatic speech yields to TalkBack; explicit tests and Bluetooth choice use existing routing',
    () async {
      final platform = TalkBackPlatform();
      final service = AndroidCompanionAudio(platform);
      addTearDown(platform.close);
      await service.speak(
        'Demo alert',
        const CompanionSettings(),
        automatic: true,
      );
      expect(platform.spoken, isEmpty);
      await service.speak('Explicit audio test', const CompanionSettings());
      expect(platform.phoneOutput, true);
      expect(platform.spoken, ['Explicit audio test']);
      platform.talkBack = false;
      await service.speak(
        'Bluetooth example',
        const CompanionSettings(phoneSpeaker: false),
        automatic: true,
      );
      expect(platform.phoneOutput, false);
      expect(platform.spoken.last, 'Bluetooth example');
    },
  );
  test(
    'pausing before audio status resolves prevents late speech playback',
    () async {
      final platform = DelayedStatusPlatform();
      final audio = AndroidCompanionAudio(platform);
      addTearDown(platform.close);
      final speaking = audio.speak(
        'This canceled example must not play',
        const CompanionSettings(),
      );
      await audio.stop();
      platform.pending.complete({'talkBack': false, 'phoneTestOutput': true});
      await speaking;
      expect(platform.spoken, isEmpty);
    },
  );
}
