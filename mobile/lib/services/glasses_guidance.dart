import 'dart:async';

import 'package:flutter/foundation.dart';
import '../controllers/live_perception_controller.dart';
import '../model/companion_settings.dart';
import '../model/device_state.dart';
import '../model/pathclear_event.dart';
import '../model/segmentation.dart';
import 'glasses_ble.dart';
import 'perception_service.dart';
import 'proximity_fusion.dart';

/// One foreground camera session for Home and Developer view. Preview by
/// itself can never request phone mode. Only the live start action can.
class GlassesGuidance extends ChangeNotifier implements PerceptionService {
  GlassesGuidance(
    this.link, {
    LivePerceptionController? camera,
    this.clock = DateTime.now,
  }) : video = camera ?? LivePerceptionController(offline: false) {
    if (video.offline) {
      throw ArgumentError('Offline samples cannot drive alerts.');
    }
    video.addListener(_frameChanged);
    _samples = link.packets.listen(_packet);
  }

  final AlertLink link;
  final DateTime Function() clock;
  final LivePerceptionController video;
  final fusion = ProximityFusion();
  final _events = StreamController<PathClearEvent>.broadcast(sync: true);
  late final StreamSubscription<int?> _samples;
  @override
  Stream<PathClearEvent> get events => _events.stream;
  @override
  bool get isMock => false;

  PathClearDeviceState _device = const PathClearDeviceState();
  CompanionSettings _settings = const CompanionSettings();
  Timer? _watch;
  String? _ip;
  int? _threshold;
  bool _active = false, _preview = false, _writing = false, _disposed = false;
  int _generation = 0;
  DateTime? _heartbeat, _lastPacket;
  Analysis? _analysis;
  Corridor? _corridor;
  String status = 'Live alerts stopped';
  String? lastClip;
  bool get active => _active;
  bool get alertsConfirmed =>
      _active && status == 'Phone mode · Live alerts active';
  bool get canStart =>
      _settings.voiceEnabled &&
      _settings.obstacleAlerts &&
      _settings.mode != ProcessingMode.standalone &&
      _device.connected &&
      _device.cameraReady &&
      _device.tofReady &&
      _ip != null &&
      _threshold != null &&
      _device.currentMode != null;

  String get readiness {
    if (_active) return status;
    if (_settings.mode == ProcessingMode.standalone) {
      return 'Standalone selected. The glasses control distance alerts.';
    }
    if (!_device.connected) return 'Connect the glasses over Bluetooth.';
    if (!_device.cameraReady) return 'Camera unavailable';
    if (!_device.tofReady) return 'Distance sensor unavailable';
    if (_ip == null) return 'Join the glasses Wi-Fi on Device.';
    if (_threshold == null || _device.currentMode == null) {
      return 'Waiting for glasses status';
    }
    if (!_settings.obstacleAlerts) return 'Enable obstacle alerts in Guidance.';
    if (!_settings.voiceEnabled) return 'Enable glasses voice clips to start.';
    return 'Ready for a stationary test';
  }

  void update(PathClearDeviceState device, CompanionSettings settings) {
    final next = device.connected && device.cameraReady ? link.glassesIp : null;
    final changed = next != _ip;
    if (changed ||
        link.thresholdMm != _threshold ||
        device.currentMode != _device.currentMode ||
        device.tofReady != _device.tofReady ||
        settings.mode != _settings.mode ||
        settings.obstacleAlerts != _settings.obstacleAlerts ||
        settings.voiceEnabled != _settings.voiceEnabled) {
      _reset();
    }
    if (changed || !device.tofReady) _lastPacket = null;
    _device = device;
    _threshold = link.thresholdMm;
    _settings = settings;
    _ip = next;
    if (changed && (_active || _preview)) video.connect(next);
    if (_active) _check();
  }

  void preview(bool enabled) {
    _preview = enabled;
    if (_active) return;
    if (enabled) {
      video.connect(_ip);
      if (video.paused) video.restart();
    } else {
      video.connect(null);
    }
  }

  void _reset() {
    _generation++;
    fusion.reset();
    _heartbeat = null;
    lastClip = null;
  }

  void _frameChanged() {
    if (_analysis != video.result) {
      _analysis = video.result;
      _corridor = _analysis == null ? null : Corridor.from(_analysis!);
    }
    if (_active) _check();
  }

  bool _fresh(DateTime? stamp, int milliseconds) {
    if (stamp == null) return false;
    final elapsed = clock().difference(stamp);
    return !elapsed.isNegative &&
        elapsed < Duration(milliseconds: milliseconds);
  }

  String? get _blocked {
    if (!_device.connected) {
      return 'Bluetooth lost. Searching for the same glasses.';
    }
    if (_ip == null) return 'Waiting for camera Wi-Fi';
    if (!canStart) return 'Waiting for glasses and sensor status';
    if (video.paused) return 'Camera paused';
    if (video.cameraError != null) return 'Camera disconnected. Retrying.';
    if (video.modelError != null) return 'Model unavailable. Retrying.';
    if (!_fresh(video.lastFrameAt, 1500)) return 'Waiting for fresh video';
    if (!_fresh(video.analyzedFrameAt, 4000)) return 'Waiting for Fast-SCNN';
    if (!_fresh(_lastPacket, 1000)) return 'Waiting for a valid distance';
    return null;
  }

  void _setStatus(String value) {
    if (_disposed || status == value) return;
    status = value;
    notifyListeners();
  }

  void _check() {
    if (!_active || _disposed) return;
    final block = _blocked;
    if (block != null) {
      if (_heartbeat != null || block != status) _reset();
      _setStatus(block);
      return;
    }
    if (_device.currentMode == PerceptionMode.full &&
        _fresh(_heartbeat, 1500)) {
      _setStatus('Phone mode · Live alerts active');
    } else {
      _setStatus('Waiting for phone mode confirmation');
    }
    if (!_writing && !_fresh(_heartbeat, heartbeatPeriod.inMilliseconds)) {
      unawaited(_send(0));
    }
  }

  void _packet(int? mm) {
    if (_disposed) return;
    if (mm != null) _lastPacket = clock();
    if (!_active ||
        _device.currentMode != PerceptionMode.full ||
        !_fresh(_heartbeat, 1500) ||
        _blocked != null) {
      return;
    }
    // Do not enqueue behind another write. A later packet is evaluated anew.
    if (_writing && mm != null && mm < _threshold!) return;
    final previous = fusion.reason;
    final event = fusion.sample(
      mm: mm,
      thresholdMm: _threshold!,
      now: clock(),
      settings: _settings,
      corridor: _corridor,
      captured: video.analyzedFrameAt,
    );
    if (event != null) {
      unawaited(_send(glassesPhrase(event)!, event));
    } else if (fusion.reason != previous) {
      notifyListeners();
    }
  }

  Future<void> _send(int id, [PathClearEvent? event]) async {
    final token = _generation;
    _writing = true;
    var ok = false;
    try {
      ok = await link.transmit(id);
    } catch (_) {
      ok = false;
    } finally {
      _writing = false;
    }
    if (!_active || _disposed || token != _generation || _blocked != null) {
      return;
    }
    if (!ok) {
      _reset();
      _setStatus('Bluetooth write failed. Waiting for reconnection.');
      return;
    }
    // Each firmware phrase also refreshes its heartbeat.
    _heartbeat = clock();
    if (event != null) {
      lastClip = 'Clip $id · ${event.type.name} ahead';
      _events.add(event);
      notifyListeners();
    }
  }

  @override
  Future<void> start(PerceptionMode mode) async {
    if (_active) return;
    if (!canStart || mode != PerceptionMode.full) {
      throw StateError('Glasses not ready');
    }
    _reset();
    _active = true;
    if (!_preview) video.connect(_ip);
    if (video.paused) video.restart();
    _watch = Timer.periodic(const Duration(milliseconds: 250), (_) => _check());
    _check();
  }

  @override
  Future<void> stop() async {
    _active = false;
    _watch?.cancel();
    _reset();
    if (!_preview) video.connect(null);
    _setStatus('Live alerts stopped');
  }

  @override
  void dispose() {
    _disposed = true;
    _active = false;
    _watch?.cancel();
    unawaited(_samples.cancel());
    video.removeListener(_frameChanged);
    video.dispose();
    unawaited(_events.close());
    super.dispose();
  }
}
