import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/device_platform.dart';

class DeviceController extends ChangeNotifier {
  DeviceController(this.platform);
  final DevicePlatform platform;
  StreamSubscription<Map<String, dynamic>>? _subscription;
  bool available = false, bluetoothMic = false, talkBack = false;
  bool phoneTestOutput = false, confirmed = false, testPlayed = false;
  bool testing = false, _disposed = false;
  String outputId = '', outputName = 'No Bluetooth audio detected';
  String? error;
  VoidCallback? onRouteLost;
  void Function(String)? onAction;
  bool get ready => available && confirmed;
  String get audioStatus => !available
      ? 'Audio disconnected'
      : confirmed
      ? (phoneTestOutput ? 'Phone audio test mode' : 'Audio checked')
      : 'Audio check needed';

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() async {
    _subscription = platform.events.listen(
      (event) {
        if (event['action'] is String) {
          onAction?.call(event['action'] as String);
        }
        if (event['outputId'] != null) _apply(event);
      },
      onError: (Object failure) {
        error = 'Device monitoring unavailable. Reopen the Android app.';
        available = confirmed = false;
        onRouteLost?.call();
        _notify();
      },
    );
    await refresh();
  }

  void _apply(Map<String, dynamic> state) {
    final nextId = state['outputId'] as String? ?? '';
    final nextAvailable = state['available'] == true;
    if (nextId != outputId || !nextAvailable) {
      final wasReady = ready;
      confirmed = testPlayed = false;
      if (wasReady) onRouteLost?.call();
    }
    outputId = nextId;
    available = nextAvailable;
    outputName =
        state['outputName'] as String? ?? 'No Bluetooth audio detected';
    bluetoothMic = state['bluetoothMic'] == true;
    talkBack = state['talkBack'] == true;
    phoneTestOutput = state['phoneTestOutput'] == true;
    _notify();
  }

  Future<void> refresh() async {
    try {
      _apply(await platform.status());
      error = null;
    } catch (_) {
      available = confirmed = false;
      error = 'Device audio is available in the Android app only.';
      onRouteLost?.call();
    }
    _notify();
  }

  Future<void> setPhoneTestOutput(bool enabled) async {
    confirmed = testPlayed = false;
    onRouteLost?.call();
    try {
      await platform.setPhoneTestOutput(enabled);
      await refresh();
    } catch (failure) {
      error = failure.toString();
    }
    _notify();
  }

  Future<void> testAudio(double rate) async {
    if (testing) return;
    confirmed = testPlayed = false;
    onRouteLost?.call();
    testing = true;
    error = null;
    _notify();
    final id = outputId;
    try {
      if (!available) {
        throw StateError('Connect Bluetooth audio in Android settings first.');
      }
      await platform.speak(
        'PathClear audio check. If you hear this through your intended speaker, choose I heard it.',
        rate,
      );
      testPlayed = id == outputId && available;
    } catch (failure) {
      error = failure.toString().replaceFirst('Bad state: ', '');
    } finally {
      testing = false;
      _notify();
    }
  }

  void confirmAudio() {
    if (testPlayed && available) confirmed = true;
    _notify();
  }

  void invalidateAudio() {
    confirmed = testPlayed = false;
    onRouteLost?.call();
    _notify();
  }

  Future<void> openSettings() async {
    try {
      await platform.openBluetoothSettings();
    } catch (failure) {
      error = failure.toString();
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
