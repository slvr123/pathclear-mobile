import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

abstract interface class VoiceInput {
  Future<bool> initialize({
    required void Function(String) onStatus,
    required void Function(String) onError,
  });
  Future<void> listen(void Function(String text, bool finalResult) onResult);
  Future<void> cancel();
}

class DeviceVoiceInput implements VoiceInput {
  final SpeechToText _recognizer = SpeechToText();
  void Function(String)? _status, _error;
  @override
  Future<bool> initialize({
    required void Function(String) onStatus,
    required void Function(String) onError,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError('Open the Android app to use voice commands.');
    }
    _status = onStatus;
    _error = onError;
    return _recognizer.initialize(
      onStatus: (value) => _status?.call(value),
      onError: (value) => _error?.call(value.errorMsg),
    );
  }

  @override
  Future<void> listen(void Function(String, bool) onResult) async {
    await _recognizer.listen(
      onResult: (result) =>
          onResult(result.recognizedWords, result.finalResult),
      listenOptions: SpeechListenOptions(
        onDevice: true,
        localeId: 'en_US',
        listenFor: const Duration(seconds: 12),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.confirmation,
      ),
    );
  }

  @override
  Future<void> cancel() => _recognizer.cancel();
}
