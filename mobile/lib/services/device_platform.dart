import 'package:flutter/services.dart';

/// Android owns audio routing and the foreground-service lifetime.
/// A connected output is not considered wearer-verified until the audio check.
abstract interface class DevicePlatform {
  Stream<Map<String, dynamic>> get events;
  Future<Map<String, dynamic>> status();
  Future<void> openBluetoothSettings();
  Future<void> setPhoneTestOutput(bool enabled);
  Future<void> startSession();
  Future<void> stopSession();
  Future<void> heartbeat();
  Future<void> speak(String text, double rate);
  Future<void> stopSpeech();
}

class AndroidDevicePlatform implements DevicePlatform {
  String speechLanguage = 'en';
  static const _methods = MethodChannel('pathclear/device');
  static const _events = EventChannel('pathclear/device_events');
  @override
  Stream<Map<String, dynamic>> get events => _events
      .receiveBroadcastStream()
      .map((event) => Map<String, dynamic>.from(event as Map));
  @override
  Future<Map<String, dynamic>> status() async => Map<String, dynamic>.from(
    await _methods.invokeMapMethod<String, dynamic>('status') ?? {},
  );
  @override
  Future<void> openBluetoothSettings() =>
      _methods.invokeMethod('bluetoothSettings');
  @override
  Future<void> setPhoneTestOutput(bool enabled) =>
      _methods.invokeMethod('phoneTestOutput', enabled);
  @override
  Future<void> startSession() => _methods.invokeMethod('startSession');
  @override
  Future<void> stopSession() => _methods.invokeMethod('stopSession');
  @override
  Future<void> heartbeat() => _methods.invokeMethod('heartbeat');
  @override
  Future<void> speak(String text, double rate) => _methods.invokeMethod(
    'speak',
    {'text': text, 'rate': rate, 'language': speechLanguage},
  );
  @override
  Future<void> stopSpeech() => _methods.invokeMethod('stopSpeech');
}
