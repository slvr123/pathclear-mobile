import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../model/app_data.dart';
import '../model/segmentation.dart';
import '../services/engine_contract.dart';
import '../services/local_store.dart';
import '../services/speech_service.dart';
import '../services/voice_input.dart';

class AppController extends ChangeNotifier {
  AppController({
    required this.store,
    required this.engine,
    required this.speech,
    VoiceInput? voiceInput,
  }) : voiceInput = voiceInput ?? DeviceVoiceInput();
  final LocalStore store;
  final SegmentationEngine engine;
  final SpeechService speech;
  final VoiceInput voiceInput;
  bool voiceInputActive = false, _speaking = false;
  DateTime? _lastFeedbackAt;
  String? _lastFeedback;
  String? lastMessage;
  DateTime? lastMessageAt, frameReceivedAt;
  bool talkBackActive = false;
  VoidCallback? onSpeechFailure;
  AppSettings settings = const AppSettings();
  List<ActivityEntry> activity = [];
  Analysis? analysis;
  DateTime? analyzedAt;
  String source = '';
  String? error;
  bool loading = true, busy = false, modelReady = false, saving = false;
  bool _disposed = false;
  bool storageReady = false;
  int _generation = 0;
  int _speechGeneration = 0;
  Future<void> _writes = Future<void>.value();
  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> load() async {
    try {
      final saved = await store.read();
      settings = saved.settings;
      activity = saved.activity;
      storageReady = true;
      error = null;
    } catch (_) {
      error =
          'The saved profile could not be read. Changes will not be saved until you retry loading.';
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> _persist() {
    if (!storageReady) {
      return Future.error(
        StateError('Saved data could not be loaded. Retry loading first.'),
      );
    }
    final snapshotSettings = settings,
        snapshotActivity = List<ActivityEntry>.of(activity);
    final result = _writes.then(
      (_) => store.write(snapshotSettings, snapshotActivity),
    );
    _writes = result.catchError((Object _) {});
    return result;
  }

  Future<bool> saveSettings(AppSettings value) async {
    if (saving) {
      return false;
    }
    saving = true;
    error = null;
    _notify();
    final previous = settings;
    settings = value;
    try {
      await _persist();
      return true;
    } catch (_) {
      settings = previous;
      error = 'Could not save changes on this device. Please retry.';
      return false;
    } finally {
      saving = false;
      _notify();
    }
  }

  void dismissError() {
    error = null;
    _notify();
  }

  void reportError(Object value) {
    error = value.toString().replaceFirst(
      RegExp(r'^(Bad state: |FormatException: |Unsupported operation: )'),
      '',
    );
    _notify();
  }

  Future<void> analyzeImage(
    Uint8List bytes,
    String label, {
    DateTime? receivedAt,
  }) => _analyze(() => engine.analyze(bytes), label, receivedAt: receivedAt);
  Future<void> verifyModel() => _analyze(engine.verifyReference, 'Model check');
  Future<void> _analyze(
    Future<Analysis> Function() action,
    String label, {
    DateTime? receivedAt,
  }) async {
    if (busy || _disposed) {
      return;
    }
    final generation = ++_generation;
    busy = true;
    error = null;
    _notify();
    try {
      await engine.initialize();
      modelReady = true;
      final result = await action();
      if (_disposed || generation != _generation) {
        return;
      }
      if (receivedAt != null &&
          DateTime.now().difference(receivedAt).inSeconds > 15) {
        throw StateError(
          'The processed image is out of date. No fresh result is available.',
        );
      }
      analysis = result;
      frameReceivedAt = receivedAt;
      analyzedAt = DateTime.now();
      source = label;
      unawaited(
        feedback(
          result.agreement == null
              ? result.spokenSummary
              : 'Model check passed. Reference agreement ${(result.agreement! * 100).toStringAsFixed(1)} percent.',
          automatic: true,
        ),
      );
      activity = [
        ActivityEntry(
          time: analyzedAt!,
          source: label,
          inferenceMs: result.inferenceMs,
          labels: result.leadingClasses
              .take(3)
              .map((i) => classNames[i])
              .toList(),
          agreement: result.agreement,
        ),
        ...activity,
      ].take(100).toList();
      try {
        await _persist();
      } catch (_) {
        error =
            'Analysis completed, but its activity record could not be saved.';
      }
    } catch (failure) {
      if (!_disposed && generation == _generation) {
        reportError(failure);
      }
    } finally {
      busy = false;
      _notify();
    }
  }

  void discardPendingResult() {
    _generation++;
  }

  Future<void> speak(String text) async {
    final speechToken = ++_speechGeneration;
    if (!settings.voiceEnabled) {
      error = 'Enable Voice feedback in Settings first.';
      _notify();
      return;
    }
    try {
      _speaking = true;
      lastMessage = text;
      lastMessageAt = DateTime.now();
      _notify();
      await speech.speak(text, rate: settings.speechRate);
    } catch (failure) {
      if (failure is PlatformException && failure.code == 'speech_canceled') {
        return;
      }
      reportError(failure);
      onSpeechFailure?.call();
    } finally {
      if (speechToken == _speechGeneration) _speaking = false;
    }
  }

  Future<void> feedback(String text, {bool automatic = false}) async {
    if (!settings.voiceEnabled || _disposed) {
      return;
    }
    if (automatic) {
      if (!settings.automaticSummaries ||
          (talkBackActive && settings.quietWithTalkBack) ||
          voiceInputActive ||
          _speaking) {
        return;
      }
      final gap = _lastFeedbackAt == null
          ? 999
          : DateTime.now().difference(_lastFeedbackAt!).inSeconds;
      if (gap < 8 || (text == _lastFeedback && gap < 30)) {
        return;
      }
      _lastFeedbackAt = DateTime.now();
      _lastFeedback = text;
    }
    await speak(text);
  }

  Future<void> repeatResult() async {
    if (analysis == null || analyzedAt == null) {
      await feedback(
        'No scene result yet. Start analysis to receive a camera image.',
      );
      return;
    }
    final age = DateTime.now()
        .difference(frameReceivedAt ?? analyzedAt!)
        .inSeconds;
    final description = analysis!.agreement == null
        ? analysis!.spokenSummary
        : 'Reference model check passed. This is a test image.';
    await feedback(
      'Last result from $source, $age seconds ago. ${age > 15 ? 'This is an old result. ' : ''}$description',
    );
  }

  Future<void> setVoiceFeedback(bool value) async {
    if (!value) {
      await stopSpeech();
    }
    final saved = await saveSettings(settings.copyWith(voiceEnabled: value));
    if (saved && value) {
      await feedback('Voice feedback enabled.');
    }
  }

  Future<void> stopSpeech() async {
    _speechGeneration++;
    _speaking = false;
    try {
      await speech.stop();
    } catch (_) {
      /* Stopping during lifecycle teardown must not block cleanup. */
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    engine.dispose();
    unawaited(voiceInput.cancel());
    unawaited(stopSpeech());
    super.dispose();
  }
}
