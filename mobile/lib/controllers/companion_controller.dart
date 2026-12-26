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
import '../services/session_log.dart';

const lowBatteryPercent = 20;

enum Reading { introduction, step, status, device, measurement }

class CompanionController extends ChangeNotifier {
  CompanionController({
    required this.store,
    required this.deviceRepository,
    required this.perception,
    required this.syncService,
    required this.audio,
    this.demoControls,
    this.haptic,
    SessionLog? sessionLog,
    DateTime Function()? now,
  }) : log = sessionLog ?? SessionLog(clock: now),
       now = now ?? DateTime.now;
  final SessionLog log;
  final Future<void> Function(bool strong)? haptic;
  bool speakerConfirmed = false;
  bool _previewOpen = false;
  void previewLogging(bool open) {
    _previewOpen = open;
    if (!open && log.current?.source == TestSource.glassesPreview) {
      log.finish();
    }
  }

  DateTime? _loggedFrame;
  void _recordFrame() {
    final video = live?.video;
    if (!settings.saveReports ||
        video == null ||
        video.result == null ||
        video.analyzedFrameAt == null ||
        video.analyzedFrameAt == _loggedFrame) {
      return;
    }
    if (_previewOpen && !guidanceRunning && log.current == null) {
      log.begin(TestSource.glassesPreview);
    }
    if (log.current?.source != TestSource.glasses &&
        log.current?.source != TestSource.glassesPreview) {
      return;
    }
    _loggedFrame = video.analyzedFrameAt;
    log.frame(video.result!);
  }

  Future<void> _cue({bool strong = false}) async {
    if (!settings.haptics) return;
    try {
      await haptic?.call(strong);
    } on PlatformException {
      // Haptics are optional. Status and controls remain available.
    } on MissingPluginException {
      return;
    }
  }

  void recordComparison(int target, int measured) {
    if (guidanceRunning || !settings.saveReports) return;
    log.begin(TestSource.distanceCheck);
    log.current!.record(
      now(),
      'range_check',
      'target_mm=$target measured_mm=$measured difference_mm=${measured - target}',
    );
    log.finish();
  }

  void confirmSpeaker(bool heard) {
    speakerConfirmed = heard;
    _notify();
  }

  void startDiscovery() {
    final repository = deviceRepository;
    if (repository is BleDeviceRepository) repository.startDiscovery();
  }

  Reading? _reading;
  Reading? get reading => _reading;

  Future<void> readAloud(
    String message, {
    Reading? source,
    bool automatic = false,
  }) async {
    error = null;
    await _speak(message, automatic: automatic, source: source);
  }

  Future<void> silence() => _stopAudio();

  void stopReading() {
    if (_reading != null) unawaited(silence());
  }

  String? get connectionHelp {
    final problem = wifiSetup?.linkProblem;
    if (problem == null || !settings.filipino) return problem;
    if (problem == bluetoothOffMessage) {
      return 'Naka-off ang Bluetooth. I-on ito para makakonekta ang salamin.';
    }
    return 'Payagan ang Nearby devices sa mga pahintulot ng app. Sa Android 11 o mas luma, i-on din ang lokasyon. Pagkatapos, piliin ang Ikonekta muli ang salamin.';
  }

  String get statusSummary {
    final t = settings.tr;
    final d = device;
    if (!d.connected) {
      return [
        t('Glasses disconnected.', 'Hindi nakakonekta ang salamin.'),
        if (guidanceRunning)
          localizedReadiness
        else
          connectionHelp ??
              t(
                'Turn on your glasses and keep them nearby. Open Device and choose Reconnect glasses.',
                'Buksan at ilapit ang salamin. Sa Gamit, piliin ang Ikonekta muli ang salamin.',
              ),
      ].join(' ');
    }
    final state = localizedReadiness;
    return [
      t('Glasses connected.', 'Nakakonekta ang salamin.'),
      d.cameraReady
          ? t('Camera ready.', 'Handa ang kamera.')
          : t('Camera unavailable.', 'Hindi magamit ang kamera.'),
      d.tofReady
          ? t('Distance sensor ready.', 'Handa ang sensor ng distansya.')
          : t(
              'Distance sensor unavailable.',
              'Hindi magamit ang sensor ng distansya.',
            ),
      if (d.batteryLevel != null)
        t(
          'Battery ${d.batteryLevel} percent.',
          'Baterya, ${d.batteryLevel} porsiyento.',
        ),
      if (live != null &&
          readiness != 'Camera unavailable' &&
          readiness != 'Distance sensor unavailable')
        state.endsWith('.') ? state : '$state.',
    ].join(' ');
  }

  String get deviceSummary {
    final d = device, t = settings.tr;
    if (!d.connected) return statusSummary;
    return [
      statusSummary,
      if (d.batteryLevel == null)
        t('Battery not reported.', 'Walang ulat sa baterya.'),
      switch (d.currentMode) {
        PerceptionMode.full => t('Phone mode.', 'Mode ng telepono.'),
        PerceptionMode.standalone => t(
          'Glasses only mode.',
          'Salamin lang ang gumagana.',
        ),
        null => t('Mode unknown.', 'Hindi alam ang mode.'),
      },
      if (wifiSetup?.thresholdMm case final mm?)
        t(
          'Warning distance ${mm / 1000} meters.',
          'Distansya ng babala, ${mm / 1000} metro.',
        ),
      wifiSetup?.glassesIp == null
          ? t(
              'No camera network address.',
              'Walang address ng network ng kamera.',
            )
          : t(
              'Camera network address received.',
              'May address ng network ng kamera.',
            ),
      speakerConfirmed
          ? t(
              'You confirmed hearing the glasses speaker.',
              'Kinumpirma mong narinig mo ang speaker ng salamin.',
            )
          : t(
              'Glasses speaker unverified.',
              'Hindi pa nakumpirma ang speaker ng salamin.',
            ),
    ].join(' ');
  }

  String get localizedReadiness {
    if (!settings.filipino) return readiness;
    return switch (readiness) {
      'Connect the glasses over Bluetooth.' =>
        'Ikonekta ang salamin sa Bluetooth.',
      'Camera unavailable' => 'Hindi magamit ang kamera.',
      'Distance sensor unavailable' => 'Hindi magamit ang sensor ng distansya.',
      'Join the glasses Wi-Fi on Device.' => 'Kumonekta sa Wi-Fi ng salamin.',
      'Waiting for glasses status' => 'Hinihintay ang katayuan ng salamin.',
      'Enable obstacle alerts in Guidance.' =>
        'I-on ang babala sa hadlang sa Gabay.',
      'Enable glasses voice clips to start.' =>
        'I-on ang boses ng salamin para magsimula.',
      'Ready for a stationary test' =>
        'Handa para sa pagsubok habang nakatigil.',
      'Standalone selected. The glasses control distance alerts.' =>
        'Ang salamin ang nagbibigay ng babala sa distansya.',
      'Phone mode · Live alerts active' =>
        'Aktibo ang mga babala mula sa telepono.',
      'Bluetooth lost. Searching for the same glasses.' =>
        'Nawala ang Bluetooth. Hinahanap ang salamin.',
      'Waiting for a valid distance' => 'Hinihintay ang sukat ng distansya.',
      'Waiting for phone mode confirmation' =>
        'Hinihintay ang kumpirmasyon ng salamin.',
      'Camera disconnected. Retrying.' =>
        'Nadiskonekta ang kamera. Sinusubukan muli.',
      'Waiting for fresh video' ||
      'Waiting for camera Wi-Fi' => 'Hinihintay ang video mula sa salamin.',
      'Waiting for Fast-SCNN' => 'Hinihintay ang pagsusuri ng larawan.',
      'Model unavailable. Retrying.' =>
        'Hindi magamit ang modelo. Sinusubukan muli.',
      'Waiting for glasses and sensor status' =>
        'Hinihintay ang salamin at sensor.',
      'Bluetooth write failed. Waiting for reconnection.' =>
        'Nabigo ang Bluetooth. Hinihintay ang muling pagkonekta.',
      _ => readiness,
    };
  }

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
    live?.video.removeListener(_recordFrame);
    live?.video.addListener(_recordFrame);
    loading = true;
    error = null;
    _notify();
    try {
      settings = await store.read();
      await log.load();
      if (!_disposed && settings.onboarded) startDiscovery();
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
    if (storageReady && wasConnected != state.connected) {
      log.connection(state.connected);
      unawaited(_cue(strong: !state.connected));
    }
    if (wasConnected != state.connected &&
        (_reading == Reading.status || _reading == Reading.device)) {
      stopReading();
    }
    if (!state.connected) speakerConfirmed = false;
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
        state.connected
            ? settings.tr(
                'Glasses reconnected.',
                'Nakakonekta muli ang salamin.',
              )
            : settings.tr('Glasses disconnected.', 'Nadiskonekta ang salamin.')
      else if (storageReady && mode != previousMode)
        mode == null
            ? '$localizedReadiness.'
            : settings.tr(
                'Processing mode changed to ${mode.label}.',
                mode == PerceptionMode.full
                    ? 'Telepono na ang nagpoproseso.'
                    : 'Salamin na ang nagpoproseso.',
              ),
      if (modeLost)
        'Demo guidance paused after the device or processing mode changed. Start again when ready.',
      if (batteryDropped)
        settings.tr(
          'Glasses battery low: $level percent.',
          'Mahina ang baterya ng salamin. $level porsiyento.',
        ),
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
      final languageChanged = value.filipino != settings.filipino;
      final onboarding = !settings.onboarded && value.onboarded;
      settings = value;
      if (onboarding) startDiscovery();
      if (!value.saveReports) log.finish();
      live?.update(_device, settings);
      if (live != null &&
          guidanceRunning &&
          !modeChanged &&
          (!settings.voiceEnabled || !settings.obstacleAlerts)) {
        await stopGuidance();
      }
      _lastAcceptedAt = null;
      if (!settings.voiceEnabled || modeChanged || languageChanged) {
        await _stopAudio();
      }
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
    stopReading();
    final mode = live == null ? effectiveMode! : PerceptionMode.full;
    final token = ++_sessionToken;
    _sessionOperations++;
    guidanceRunning = true;
    _loggedFrame = live?.video.analyzedFrameAt;
    if (settings.saveReports) {
      log.begin(live == null ? TestSource.simulation : TestSource.glasses);
    }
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
        unawaited(_cue());
        notice = live == null
            ? 'Demo guidance started.'
            : settings.tr(
                'Live test started. Keep PathClear open.',
                'Nagsimula ang pagsubok. Panatilihing bukas ang PathClear.',
              );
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
      unawaited(_cue(strong: true));
      notice = live == null
          ? 'Demo guidance stopped.'
          : settings.tr(
              'Phone alerts stopped. Check the glasses mode on Device.',
              'Huminto ang mga babala ng telepono. Tingnan ang mode ng salamin.',
            );
    }
    if (guidanceRunning || log.current?.source == TestSource.glasses) {
      log.finish();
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
        log.alert(event.type.name);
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
    log.alert(event.type.name);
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

  Future<void> _speak(
    String text, {
    bool automatic = false,
    Reading? source,
  }) async {
    if (_disposed || (_speaking && automatic)) return;
    final token = ++_speechToken;
    _speaking = true;
    final previous = _reading;
    _reading = source;
    if (previous != source) _notify();
    try {
      await audio.speak(text, settings, automatic: automatic);
    } catch (failure) {
      if (token != _speechToken) return;
      if (failure is PlatformException && failure.code == 'speech_canceled') {
        return;
      }
      error = settings.tr(
        'Speech unavailable. Check media volume, the offline English voice and audio output.',
        'Hindi magamit ang boses. Suriin ang lakas ng tunog at kung may naka-install na offline na boses sa Filipino.',
      );
    } finally {
      if (token == _speechToken) {
        _speaking = false;
        _reading = null;
        _notify();
      }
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
    live != null
        ? settings.tr(
            'PathClear phone speech check. You can change the voice speed in Settings.',
            'Pagsubok ng boses ng telepono. Maaari mong baguhin ang bilis sa Settings.',
          )
        : settings.tr(
            'PathClear speech check. This is a demo example. Vehicle on your right.',
            'Pagsubok ng boses ng PathClear. Halimbawa lamang ito. May sasakyan sa kanan.',
          ),
  );
  Future<void> _stopAudio() async {
    final token = ++_speechToken;
    final wasReading = _reading != null;
    _reading = null;
    _speaking = false;
    try {
      await audio.stop();
    } catch (_) {
      /* Cleanup also runs on the web preview. */
    }
    if (wasReading && token == _speechToken) _notify();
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
          : settings.tr(
              'Warning distance saved on the glasses.',
              'Nai-save ang distansya sa salamin.',
            );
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
        : settings.tr(
            'Reconnecting to the glasses.',
            'Muling ikinokonekta ang salamin.',
          );
  });
  Future<void> testDevice() => _deviceAction(() async {
    final report = await deviceRepository.testDevice();
    return settings.filipino ? statusSummary : report;
  });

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
    live?.video.removeListener(_recordFrame);
    log.finish();
    log.dispose();
    perception.dispose();
    deviceRepository.dispose();
    super.dispose();
  }
}
