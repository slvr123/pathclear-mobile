import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/esp32_camera.dart';
import 'app_controller.dart';
import 'device_controller.dart';

enum SessionPhase { idle, connecting, ready, running, paused, interrupted }

/// Screen-independent session. One capture/inference is in flight at a time.
class SessionController extends ChangeNotifier {
  SessionController({
    required this.app,
    required this.device,
    Esp32Camera Function()? createRemote,
  }) : _createRemote = createRemote ?? Esp32Camera.new {
    device.onRouteLost = () {
      if (running || _startingService) {
        unawaited(
          pause(
            reason:
                'Audio changed or disconnected. Check audio before resuming.',
          ),
        );
      }
    };
    _freshness = Timer.periodic(const Duration(seconds: 1), (_) {
      if (running && receivedAt != null && frameAge > 15) {
        unawaited(
          pause(
            reason: 'Camera image is out of date. Reconnect before resuming.',
          ),
        );
      }
      if (receivedAt != null) _notify();
    });
  }
  final AppController app;
  final DeviceController device;
  final Esp32Camera Function() _createRemote;
  Esp32Camera? _remote;
  Timer? _freshness;
  bool _disposed = false, _working = false, _startingService = false;
  int _generation = 0;
  SessionPhase phase = SessionPhase.idle;
  String message = 'Connect your eyewear and check audio to begin.';
  DateTime? receivedAt;
  Uint8List? frame;
  bool get running => phase == SessionPhase.running;
  bool get connecting => phase == SessionPhase.connecting;
  bool get occupied => running || connecting || _working || _startingService;
  int get frameAge => receivedAt == null
      ? 999
      : DateTime.now().difference(receivedAt!).inSeconds;
  String get cameraStatus => connecting
      ? 'Connecting camera'
      : frame == null
      ? 'Camera disconnected'
      : frameAge > 15
      ? 'Camera image out of date'
      : 'Camera frame received';
  String get status => switch (phase) {
    SessionPhase.idle => 'Ready to set up',
    SessionPhase.connecting => 'Connecting',
    SessionPhase.ready => 'Camera checked',
    SessionPhase.running =>
      app.settings.voiceEnabled
          ? 'Analysis running'
          : 'Analysis running · muted',
    SessionPhase.paused => 'Analysis paused',
    SessionPhase.interrupted => 'Session interrupted',
  };
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _current(int token) => !_disposed && token == _generation;

  Future<void> connect() async {
    if (occupied || app.busy) return;
    final token = ++_generation;
    phase = SessionPhase.connecting;
    message = 'Waiting for a fresh camera image.';
    _notify();
    try {
      cameraFrameUri(app.settings.cameraAddress);
      _remote?.close();
      _remote = _createRemote();
      final bytes = await _remote!.capture(app.settings.cameraAddress);
      if (!_current(token)) return;
      frame = bytes;
      receivedAt = DateTime.now();
      phase = SessionPhase.ready;
      message = 'Camera image received. Analysis has not started.';
      unawaited(app.feedback('Camera image received.'));
    } catch (failure) {
      if (_current(token)) {
        _remote?.close();
        _remote = null;
        frame = null;
        receivedAt = null;
        phase = SessionPhase.interrupted;
        message =
            'Camera connection failed. ${failure.toString().replaceFirst('Bad state: ', '')}';
        app.reportError(message);
      }
    } finally {
      if (_current(token)) _notify();
    }
  }

  Future<void> start() async {
    if (occupied || app.busy) return;
    final intent = _generation;
    await device.refresh();
    if (!_current(intent)) return;
    if (!device.ready) {
      message = 'Open Device and complete the audio check first.';
      _notify();
      return;
    }
    await connect();
    if (phase != SessionPhase.ready || !device.ready) return;
    final token = _generation;
    _startingService = true;
    try {
      await device.platform.startSession();
      if (!_current(token) || !device.ready) {
        await device.platform.stopSession();
        return;
      }
      phase = SessionPhase.running;
      message = 'Scene analysis is active. Pause or stop at any time.';
      _notify();
      unawaited(_loop(token));
    } catch (failure) {
      if (_current(token)) {
        await pause(reason: 'Could not start a pocketed session. $failure');
      }
    } finally {
      _startingService = false;
      _notify();
    }
  }

  Future<void> _loop(int token) async {
    while (_current(token) && running) {
      await analyzeOnce(token: token);
      if (!_current(token) || !running) break;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
  }

  Future<void> analyzeOnce({int? token}) async {
    if (_working || app.busy) return;
    if (_remote == null) await connect();
    if (_remote == null) return;
    final operation = token ?? _generation;
    _working = true;
    try {
      final bytes = await _remote!.capture(app.settings.cameraAddress);
      if (!_current(operation)) return;
      receivedAt = DateTime.now();
      frame = bytes;
      _notify();
      final before = app.analyzedAt;
      await app.analyzeImage(bytes, 'Eyewear camera', receivedAt: receivedAt);
      if (!_current(operation)) return;
      if (app.analyzedAt == before) {
        throw StateError(app.error ?? 'No new result available.');
      }
      if (running) await device.platform.heartbeat();
    } catch (failure) {
      if (_current(operation)) {
        await pause(
          reason:
              'Analysis interrupted. ${failure.toString().replaceFirst('Bad state: ', '')}',
        );
      }
    } finally {
      _working = false;
      _notify();
    }
  }

  Future<void> pause({String? reason}) async {
    ++_generation;
    app.discardPendingResult();
    _remote?.close();
    _remote = null;
    phase = reason == null ? SessionPhase.paused : SessionPhase.interrupted;
    message = reason ?? 'Analysis paused. Resume to receive fresh images.';
    _notify();
    await app.stopSpeech();
    try {
      await device.platform.stopSession();
    } catch (_) {
      /* Already stopped. */
    }
    if (reason != null) app.reportError(reason);
  }

  Future<void> stop() async {
    await pause();
    frame = null;
    receivedAt = null;
    phase = SessionPhase.idle;
    message = 'Session stopped. Camera disconnected.';
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    _freshness?.cancel();
    _remote?.close();
    device.onRouteLost = null;
    app.discardPendingResult();
    unawaited(device.platform.stopSession().catchError((Object _) {}));
    super.dispose();
  }
}
