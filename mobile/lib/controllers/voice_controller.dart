import 'dart:async';
import 'package:flutter/foundation.dart';
import '../model/voice_command.dart';
import '../services/voice_input.dart';

/// Owns one explicit, bounded listening session. Partial results never execute.
class VoiceController extends ChangeNotifier {
  VoiceController({
    required this.input,
    required this.beforeListen,
    required this.execute,
    required this.onActiveChanged,
    this.onFailure,
  });
  final VoiceInput input;
  final Future<void> Function() beforeListen;
  final Future<void> Function(VoiceCommand) execute;
  final void Function(bool) onActiveChanged;
  final Future<void> Function(String)? onFailure;
  String message = 'Tap to speak a command.';
  bool active = false, listening = false;
  int _generation = 0;
  bool _disposed = false;
  Timer? _timeout, _endGrace;
  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  bool _current(int token) => !_disposed && token == _generation;
  Future<void> start() async {
    if (active || _disposed) {
      return;
    }
    final token = ++_generation;
    active = true;
    onActiveChanged(true);
    message = 'Preparing microphone...';
    _notify();
    _timeout = Timer(const Duration(seconds: 20), () {
      if (_current(token)) {
        unawaited(_fail('No command received. Tap the microphone to retry.'));
      }
    });
    try {
      await beforeListen();
      if (!_current(token)) {
        return;
      }
      final available = await input.initialize(
        onStatus: (status) {
          if (!_current(token)) {
            return;
          }
          if (status == 'listening') {
            listening = true;
            message = 'Listening. Say one command.';
            _notify();
          }
          if (status == 'done' || status == 'notListening') {
            _endGrace?.cancel();
            _endGrace = Timer(const Duration(seconds: 2), () {
              if (_current(token)) {
                unawaited(_fail('No command recognized. Tap to try again.'));
              }
            });
          }
        },
        onError: (error) {
          if (_current(token)) {
            unawaited(_fail(_explain(error)));
          }
        },
      );
      if (!_current(token)) {
        return;
      }
      if (!available) {
        throw StateError(
          'Microphone permission or speech recognition is unavailable. Check Android app permissions and speech services.',
        );
      }
      listening = true;
      message = 'Listening. Say one command.';
      _notify();
      await input.listen((text, finalResult) {
        if (!_current(token)) {
          return;
        }
        message = text.isEmpty ? 'Listening...' : 'Heard: $text';
        _notify();
        if (finalResult) {
          unawaited(_finish(text, token));
        }
      });
    } catch (error) {
      if (_current(token)) {
        await _fail(error.toString().replaceFirst('Bad state: ', ''));
      }
    }
  }

  Future<void> _finish(String text, int token) async {
    if (!_current(token)) {
      return;
    }
    final actionToken = ++_generation;
    _timeout?.cancel();
    _endGrace?.cancel();
    listening = false;
    _notify();
    try {
      await input.cancel();
      if (!_current(actionToken)) {
        return;
      }
      final command = parseVoiceCommand(text);
      if (command == null) {
        message = 'Command not recognized. Tap Help for examples.';
        await onFailure?.call(message);
        return;
      }
      await execute(command);
    } catch (error) {
      if (_current(actionToken)) {
        message = error.toString().replaceFirst('Bad state: ', '');
      }
    } finally {
      if (_current(actionToken)) {
        active = false;
        onActiveChanged(false);
        _notify();
      }
    }
  }

  Future<void> _fail(String text) async {
    final token = _generation + 1;
    await cancel();
    if (!_disposed && token == _generation) {
      message = text;
      _notify();
      await onFailure?.call(text);
    }
  }

  Future<void> cancel() async {
    _generation++;
    _timeout?.cancel();
    _endGrace?.cancel();
    listening = false;
    active = false;
    message = 'Microphone off.';
    onActiveChanged(false);
    _notify();
    try {
      await input.cancel();
    } catch (_) {
      /* Cleanup must not prevent touch controls. */
    }
  }

  String _explain(String code) {
    if (code.contains('permission')) {
      return 'Allow microphone access in Android app settings, then retry.';
    }
    if (code.contains('no_match') || code.contains('timeout')) {
      return 'No speech recognized. Tap and say one command clearly.';
    }
    if (code.contains('language') || code.contains('network')) {
      return 'Speech recognition is unavailable. Check the phone\'s English speech pack and recognizer settings.';
    }
    return 'Speech recognition stopped ($code). Tap to retry; touch controls still work.';
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(cancel());
    super.dispose();
  }
}
