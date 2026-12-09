import 'device_platform.dart';

abstract interface class SpeechService {
  Future<void> speak(String text, {double rate = .45});
  Future<void> stop();
}

class DeviceSpeech implements SpeechService {
  DeviceSpeech(this.platform);
  final DevicePlatform platform;
  @override
  Future<void> speak(String text, {double rate = .45}) =>
      platform.speak(text, rate);

  @override
  Future<void> stop() => platform.stopSpeech();
}
