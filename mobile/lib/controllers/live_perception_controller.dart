import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../model/segmentation.dart';
import '../services/engine.dart';
import '../services/esp32_camera.dart';

Stream<Uint8List> _sample() async* {
  final data = await rootBundle.load('assets/reference/source_rgb.png');
  yield data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// Read-only diagnostics. No guidance, Bluetooth writes or speech dependencies.
class LivePerceptionController extends ChangeNotifier {
  LivePerceptionController({
    required this.offline,
    this.engineFactory = createFrameEngine,
    this.camera = mjpegFrames,
    this.clock = DateTime.now,
  }) : turns = offline ? 0 : 1;

  final bool offline;
  final DateTime Function() clock;
  DateTime? lastFrameAt, analyzedFrameAt;
  Timer? _retry;
  int _failures = 0;
  final FrameEngine Function() engineFactory;
  final Stream<Uint8List> Function(String address) camera;
  final original = ValueNotifier<Uint8List?>(null);
  FrameEngine? _engine;
  StreamSubscription<Uint8List>? _subscription;
  final _window = Stopwatch();
  int _received = 0, _generation = 0;
  int turns;
  bool _busy = false, paused = false;
  (Uint8List, DateTime)? _pending;
  Analysis? result;
  String? cameraError, modelError;
  double? fps;
  String? _ip;
  bool get streaming =>
      !offline && !paused && original.value != null && cameraError == null;

  void connect(String? ip) {
    _ip = ip;
    if (!paused) restart();
  }

  void _cancel() {
    _retry?.cancel();
    _retry = null;
    _generation++;
    _pending = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _window.stop();
    fps = null;
    lastFrameAt = analyzedFrameAt = null;
  }

  void pause() {
    _cancel();
    paused = true;
    notifyListeners();
  }

  void restart() {
    _cancel();
    paused = false;
    result = null;
    original.value = null;
    cameraError = modelError = null;
    _received = 0;
    _window.reset();
    final id = _generation;
    if (offline || _ip != null) {
      final frames = offline
          ? _sample()
          : camera('http://$_ip:81/stream').timeout(const Duration(seconds: 5));
      _subscription = frames.listen(
        (bytes) {
          if (id != _generation) return;
          final first = original.value == null;
          final captured = lastFrameAt = clock();
          original.value = bytes;
          var update = first;
          if (!offline) {
            if (first) {
              _window.start();
            } else {
              _received++;
              final ms = _window.elapsedMilliseconds;
              if (ms >= 1000) {
                fps = _received * 1000 / ms;
                _received = 0;
                _window.reset();
                update = true;
              }
            }
          }
          if (update) notifyListeners();
          if (modelError == null) _submit(bytes, captured);
        },
        onError: (Object error) => _failed(id),
        onDone: () {
          if (!offline) _failed(id);
        },
      );
    }
    notifyListeners();
  }

  void _failed(int id) {
    if (id != _generation) return;
    _cancel();
    original.value = null;
    result = null;
    cameraError = offline
        ? 'Sample unavailable. Restart to retry.'
        : 'Video unavailable. Check glasses Wi-Fi. Retrying automatically.';
    _scheduleRetry();
    notifyListeners();
  }

  void _scheduleRetry() {
    if (offline || paused || _ip == null || _retry != null) return;
    final seconds = [1, 2, 4, 8][_failures.clamp(0, 3)];
    _failures++;
    _retry = Timer(Duration(seconds: seconds), restart);
  }

  void rotate() {
    turns = (turns + 1) % 4;
    restart();
  }

  // Keep one in flight and overwrite the waiting slot on every new frame.
  // A completed request belongs only to the session that submitted it.
  void _submit(Uint8List bytes, DateTime captured) {
    if (_busy) {
      _pending = (bytes, captured);
      return;
    }
    unawaited(_analyze(bytes, captured, _generation));
  }

  Future<void> _analyze(Uint8List bytes, DateTime captured, int id) async {
    _busy = true;
    try {
      final engine = _engine ??= engineFactory();
      final work = engine.analyzeFrame(bytes, turns);
      final next = offline
          ? await work
          : await work.timeout(const Duration(seconds: 12));
      if (id != _generation) return;
      _failures = 0;
      analyzedFrameAt = captured;
      result = next;
      notifyListeners();
    } catch (_) {
      _engine?.dispose();
      _engine = null;
      if (id != _generation) return;
      _pending = null;
      result = null;
      modelError = offline
          ? 'Segmentation unavailable. Restart to retry on Android.'
          : 'Segmentation unavailable. Retrying automatically.';
      _scheduleRetry();
      notifyListeners();
    } finally {
      _busy = false;
      final next = _pending;
      _pending = null;
      if (next != null) _submit(next.$1, next.$2);
    }
  }

  @override
  void dispose() {
    _cancel();
    _engine?.dispose();
    _engine = null;
    original.dispose();
    super.dispose();
  }
}
