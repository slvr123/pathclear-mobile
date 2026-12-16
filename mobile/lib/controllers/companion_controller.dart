import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../model/companion_settings.dart';
import '../model/device_state.dart';
import '../model/pathclear_event.dart';
import '../services/companion_audio.dart';
import '../services/companion_device.dart';
import '../services/companion_store.dart';
import '../services/glasses_ble.dart';
import '../services/glasses_guidance.dart';
import '../services/guidance_engine.dart';
import '../services/perception_service.dart';

const lowBatteryPercent = 20;

class CompanionController extends ChangeNotifier {
  CompanionController({
    required this.store,
    required this.deviceRepository,
    required this.perception,
    required this.syncService,
    required this.audio,
    this.demoControls,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;
  final CompanionStore store;
  final PathClearDeviceRepository deviceRepository;
  final PerceptionService perception;
  final SettingsSyncService syncService;
  final CompanionAudio audio;
  final DemoDeviceControls? demoControls;
  final DateTime Function() now;
  final GuidanceEngine guidance = GuidanceEngine();
  CompanionSettings settings = const CompanionSettings();
  PathClearDeviceState _device = const PathClearDeviceState();
  StreamSubscription<PathClearDeviceState>? _deviceSubscription;
  StreamSubscription<PathClearEvent>? _eventSubscription;
  bool loading = true, storageReady = false, saving = false;
  bool working = false, syncing = false, guidanceRunning = false;
  bool _disposed = false, _speaking = false, _batteryLow = false;
  int _stateRevision = 0, _sessionToken = 0, _speechToken = 0;
  int _sessionOperations = 0;
  String? error, notice, lastGuidance;
  DateTime? lastGuidanceAt, _lastAcceptedAt, _lastSync;
  String? _syncedPayload;
  PerceptionMode? _sessionMode;

  bool get busy => saving || working || syncing || _sessionOperations > 0;
  bool get isMock => deviceRepository.isMock || perception.isMock;
  PathClearDeviceState get device => _device.withSync(_lastSync);
  PerceptionMode? get effectiveMode {
    final expected = _device.resolve(settings.mode);
    return expected == _device.currentMode ? expected : null;
  }

  GlassesGuidance? get live =>
      perception is GlassesGuidance ? perception as GlassesGuidance : null;
  bool get ready => storageReady && (live?.canStart ?? (effectiveMode != null));
  bool get settingsPending =>
      _syncedPayload != jsonEncode(settings.devicePayload);
  String get readiness =>
      live?.readiness ??
      (!_device.connected
          ? 'Glasses disconnected'
          : !_device.cameraReady
          ? 'Camera unavailable'
          : !_device.tofReady
          ? 'Distance sensor unavailable'
          : effectiveMode == null
          ? 'Selected processing unavailable'
          : guidanceRunning
          ? 'Demo guidance active'
          : 'Ready for a demo');

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    if (storageReady || _disposed) return;
    live?.removeListener(_notify);
    live?.addListener(_notify);
    loading = true;
    error = null;
    _notify();
    try {
      settings = await store.read();
      if (_disposed) return;
      _deviceSubscription ??= deviceRepository.states.listen(
        _receiveState,
        onError: (Object _) {
          _receiveState(const PathClearDeviceState());
          error = 'Device status could not be read. Reconnect to retry.';
          _notify();
        },
      );
      _eventSubscription ??= perception.events.listen(
        _receiveEvent,
        onError: (Object _) {
          unawaited(stopGuidance());
          error = 'Guidance stopped because perception events are unavailable.';
          _notify();
        },
      );
      await deviceRepository.requestMode(settings.mode);
      _receiveState(await deviceRepository.read());
      storageReady = true;
    } catch (_) {
      error =
          'Could not load saved preferences or device state. Retry before making changes. Existing saved data is preserved.';
    } finally {
      loading = false;
      _notify();
    }
  }

  void _receiveState(PathClearDeviceState state) {
    if (_disposed) return;
    _stateRevision++;
    final wasConnected = _device.connected;
    final previousMode = effectiveMode;
    _device = state;
    live?.update(state, settings);
    if (live != null && previousMode != effectiveMode) {
      lastGuidance = null;
      lastGuidanceAt = null;
    }
    if (!state.connected) {
      _syncedPayload = null;
      _lastSync = null;
    }
    // Status announcements go through `notice`, a polite live region on every tab (docs/app/companion-foundation.md).
    final mode = effectiveMode;
    final level = state.batteryLevel;
    final modeLost =
        live == null &&
        guidanceRunning &&
        (mode == null || mode != _sessionMode);
    final low = level != null && level <= lowBatteryPercent;
    final batteryDropped = low && !_batteryLow;
    if (level != null) _batteryLow = low;
    final announcement = [
      if (storageReady && wasConnected != state.connected)
        state.connected ? 'Glasses reconnected.' : 'Glasses disconnected.'
      else if (storageReady && mode != previousMode)
        mode == null
            ? '$readiness.'
            : 'Processing mode changed to ${mode.label}.',
      if (modeLost)
        'Demo guidance paused after the device or processing mode changed. Start again when ready.',
      if (batteryDropped) 'Glasses battery low: $level percent.',
    ].join(' ');
    // Runs to its first await, setting "stopped"; the line below replaces it.
    if (modeLost) unawaited(stopGuidance());
    if (announcement.isNotEmpty) notice = announcement;
    _notify();
  }

  Future<bool> saveSettings(CompanionSettings value) async {
    if (busy || !storageReady || _disposed) return false;
    saving = true;
    error = null;
    notice = null;
    _notify();
    try {
      await store.write(value);
      if (_disposed) return false;
      final modeChanged = value.mode != settings.mode;
      settings = value;
      live?.update(_device, settings);
      if (live != null &&
          guidanceRunning &&
          !modeChanged &&
          (!settings.voiceEnabled || !settings.obstacleAlerts)) {
        await stopGuidance();
      }
      _lastAcceptedAt = null;
      if (!settings.voiceEnabled || modeChanged) await _stopAudio();
      if (modeChanged) {
        await stopGuidance();
        await deviceRepository.requestMode(value.mode);
      }
      return true;
    } catch (_) {
      error =
          'Could not save preferences or apply the selected mode. Retry and check device status.';
      return false;
    } finally {
      saving = false;
      _notify();
    }
  }

  Future<void> startGuidance() async {
    if (busy || guidanceRunning || !ready || _disposed) return;
    final mode = live == null ? effectiveMode! : PerceptionMode.full;
    final token = ++_sessionToken;
    _sessionOperations++;
    guidanceRunning = true;
    _sessionMode = mode;
    lastGuidance = null;
    lastGuidanceAt = _lastAcceptedAt = null;
    error = notice = null;
    _notify();
    try {
      await perception.start(mode);
      if (_disposed || token != _sessionToken) {
        await perception.stop();
      } else {
        notice = live == null
            ? 'Demo guidance started.'
            : 'Live test started. Keep PathClear open.';
      }
    } catch (_) {
      guidanceRunning = false;
      error = live == null
          ? 'Could not start demo guidance. Try again.'
          : 'Could not start live alerts. Check Device.';
      await stopGuidance();
    } finally {
      _sessionOperations--;
      _notify();
    }
  }

  Future<void> stopGuidance() async {
    if (_disposed) return;
    _sessionOperations++;
    _sessionToken++;
    if (guidanceRunning) {
      notice = live == null
          ? 'Demo guidance stopped.'
          : 'Phone alerts stopped. Check the glasses mode on Device.';
    }
    guidanceRunning = false;
    _sessionMode = null;
    _notify();
    try {
      await perception.stop();
    } catch (_) {
      error =
          'Perception could not be stopped. Reopen the app before testing again.';
    }
    await _stopAudio();
    _sessionOperations--;
    _notify();
  }

  void _receiveEvent(PathClearEvent event) {
    // Real events report a completed write. Never route them through demo audio.
    if (live != null) {
      if (!_disposed && guidanceRunning) {
        lastGuidance = live!.lastClip;
        lastGuidanceAt = event.timestamp;
        _notify();
      }
      return;
    }
    if (_disposed ||
        !guidanceRunning ||
        !ready ||
        effectiveMode != _sessionMode) {
      return;
    }
    if (event.source == PerceptionSource.phone &&
        _sessionMode != PerceptionMode.full) {
      return;
    }
    if (event.source == PerceptionSource.standalone &&
        _sessionMode != PerceptionMode.standalone) {
      return;
    }
    final time = now();
    final message = guidance.message(event, settings, time);
    if (message == null) return;
    if (event.priority != EventPriority.urgent &&
        _lastAcceptedAt != null &&
        time.difference(_lastAcceptedAt!) <
            Duration(seconds: settings.frequency.gapSeconds)) {
      return;
    }
    _lastAcceptedAt = time;
    lastGuidance = message;
    lastGuidanceAt = event.timestamp;
    _notify();
    if (!settings.voiceEnabled ||
        !deviceRepository.isMock && perception.isMock) {
      return;
    }
    // The glasses clip replaces phone speech, so the alert is not heard twice.
    final id = glassesPhrase(event);
    if (deviceRepository case final GlassesPhrases glasses
        when id != null && glasses.playPhrase(id)) {
      return;
    }
    unawaited(_speak('Demo. $message', automatic: true));
  }

  Future<void> _speak(String text, {bool automatic = false}) async {
    if (_disposed || (_speaking && automatic)) return;
    final token = ++_speechToken;
    _speaking = true;
    try {
      await audio.speak(text, settings, automatic: automatic);
    } catch (failure) {
      if (failure is PlatformException && failure.code == 'speech_canceled') {
        return;
      }
      error =
          'Speech unavailable. On Android, check media volume, the offline English voice, and your selected audio output.';
    } finally {
      if (token == _speechToken) _speaking = false;
      _notify();
    }
  }

  Future<void> repeatGuidance() async {
    if (lastGuidance == null ||
        lastGuidanceAt == null ||
        now().difference(lastGuidanceAt!) > const Duration(seconds: 5)) {
      notice =
          'No fresh demo message to repeat. Start guidance to hear new examples.';
      _notify();
      return;
    }
    await _speak('Demo. $lastGuidance');
  }

  Future<void> testSpeech() => _speak(
    'PathClear speech check. This is a demo example. Vehicle on your right.',
  );
  Future<void> _stopAudio() async {
    _speechToken++;
    _speaking = false;
    try {
      await audio.stop();
    } catch (_) {
      /* Cleanup also runs on the web preview. */
    }
  }

  Future<void> synchronize() async {
    if (busy || !storageReady || !device.connected) return;
    syncing = true;
    error = notice = null;
    final snapshot = settings;
    final revision = _stateRevision;
    _notify();
    try {
      final time = await syncService.synchronize(snapshot);
      if (_disposed) return;
      if (!device.connected || revision != _stateRevision) {
        throw StateError('Device changed during synchronization.');
      }
      _syncedPayload = jsonEncode(snapshot.devicePayload);
      _lastSync = time;
      notice = syncService.isMock
          ? 'Demo synchronization complete. Preferences were copied to an in-memory mock, not sent to glasses.'
          : 'Warning distance saved on the glasses.';
    } catch (_) {
      error =
          'Settings were not confirmed by the device. Reconnect and synchronize again.';
    } finally {
      syncing = false;
      _notify();
    }
  }

  void selectScenario(DemoScenario scenario) {
    if (busy || demoControls == null) return;
    _syncedPayload = null;
    _lastSync = null;
    notice = error = null;
    demoControls!.selectScenario(scenario);
  }

  Future<void> reconnect() => _deviceAction(() async {
    await stopGuidance();
    await deviceRepository.reconnect();
    _syncedPayload = null;
    _lastSync = null;
    return deviceRepository.isMock
        ? 'Demo glasses reconnected. No real connection was attempted.'
        : 'Reconnecting to the glasses.';
  });
  Future<void> testDevice() => _deviceAction(deviceRepository.testDevice);

  GlassesWifiSetup? get wifiSetup => switch (deviceRepository) {
    final GlassesWifiSetup w => w,
    _ => null,
  };

  /// Returns false when the input was rejected, so the form keeps the text.
  Future<bool> sendHotspot(String ssid, String password) async {
    try {
      hotspotPayload(ssid, password);
    } on FormatException catch (e) {
      error = e.message;
      notice = null;
      _notify();
      return false;
    }
    await _deviceAction(() async {
      await wifiSetup!.sendHotspot(ssid, password);
      return 'Hotspot details sent. The glasses are joining $ssid. This can take up to 30 seconds.';
    });
    return error == null;
  }

  Future<void> _deviceAction(Future<String> Function() action) async {
    if (busy || _disposed) return;
    working = true;
    error = notice = null;
    _notify();
    try {
      notice = await action();
    } catch (_) {
      error = 'Device action failed. Reconnect and retry.';
    } finally {
      working = false;
      _notify();
    }
  }

  void dismissMessage() {
    error = notice = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    guidanceRunning = false;
    _sessionToken++;
    unawaited(_deviceSubscription?.cancel());
    unawaited(_eventSubscription?.cancel());
    unawaited(_stopAudio());
    live?.removeListener(_notify);
    perception.dispose();
    deviceRepository.dispose();
    super.dispose();
  }
}
