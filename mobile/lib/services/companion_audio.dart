import '../model/companion_settings.dart';
import 'device_platform.dart';
import 'speech_service.dart';

abstract interface class CompanionAudio {
  Future<void> speak(
    String text,
    CompanionSettings settings, {
    bool automatic = false,
  });
  Future<void> stop();
}

/// Reuses the existing Android offline TTS and explicit audio routing.
class AndroidCompanionAudio implements CompanionAudio {
  AndroidCompanionAudio(this.platform) : speech = DeviceSpeech(platform);
  final DevicePlatform platform;
  final SpeechService speech;
  int _generation = 0;
  @override
  Future<void> speak(
    String text,
    CompanionSettings settings, {
    bool automatic = false,
  }) async {
    final token = ++_generation;
    final status = await platform.status();
    if (token != _generation) return;
    if (automatic && settings.quietWithTalkBack && status['talkBack'] == true) {
      return;
    }
    if (status['phoneTestOutput'] != settings.phoneSpeaker) {
      await platform.setPhoneTestOutput(settings.phoneSpeaker);
    }
    if (token != _generation) return;
    if (platform case final AndroidDevicePlatform device) {
      device.speechLanguage = settings.filipino ? 'fil' : 'en';
    }
    await speech.speak(text, rate: settings.speechRate);
  }

  @override
  Future<void> stop() {
    _generation++;
    return speech.stop();
  }
}
