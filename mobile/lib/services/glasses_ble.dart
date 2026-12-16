import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../model/companion_settings.dart';
import '../model/device_state.dart';
import '../model/pathclear_event.dart';
import 'companion_device.dart';

// Mirror of firmware/config.h. Change both together and bump FW_VERSION.
final glassesService = Guid('7a1c0001-5f3e-4c8b-9d2a-70617468636c');
final _tofUuid = Guid('7a1c0002-5f3e-4c8b-9d2a-70617468636c');
final _phraseUuid = Guid('7a1c0003-5f3e-4c8b-9d2a-70617468636c');
final _thresholdUuid = Guid('7a1c0004-5f3e-4c8b-9d2a-70617468636c');
final _statusUuid = Guid('7a1c0005-5f3e-4c8b-9d2a-70617468636c');
final _hotspotUuid = Guid('7a1c0006-5f3e-4c8b-9d2a-70617468636c');
const heartbeatPeriod = Duration(milliseconds: 500);

/// `mode=phone;ip=192.168.43.57;wifi=up;...` from the Status characteristic.
Map<String, String> parseGlassesStatus(String text) => {
  for (final part in text.split(';'))
    if (part.indexOf('=') case final i when i > 0)
      part.substring(0, i).trim(): part.substring(i + 1).trim(),
};

/// ToF characteristic: uint16 little endian, millimetres; 0xFFFF means no valid reading.
int? tofMillimetres(List<int> v) {
  if (v.length != 2 || v.any((byte) => byte < 0 || byte > 255)) return null;
  final mm = v[0] | v[1] << 8;
  return mm > 0 && mm <= 4000 ? mm : null;
}

enum RangeStatus { missing, invalid, stale, valid }

typedef RangeSample = ({RangeStatus status, int? mm});

/// Expire at the BLE boundary, even when the view is closed. The firmware
/// sends at 10 Hz, including repeated values for stationary targets.
class DistanceMonitor extends ValueNotifier<RangeSample> {
  DistanceMonitor() : super((status: RangeStatus.missing, mm: null));
  Timer? _expiry;

  void receive(List<int> bytes) {
    _expiry?.cancel();
    final mm = tofMillimetres(bytes);
    value = (
      status: mm == null ? RangeStatus.invalid : RangeStatus.valid,
      mm: mm,
    );
    _expiry = Timer(const Duration(seconds: 1), () {
      value = (status: RangeStatus.stale, mm: null);
    });
  }

  void clear() {
    _expiry?.cancel();
    value = (status: RangeStatus.missing, mm: null);
  }

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }
}

int? reportedThreshold(Map<String, String> status) {
  final mm = int.tryParse(status['thr'] ?? '');
  return mm != null && mm >= 300 && mm <= 3500 ? mm : null;
}

PathClearDeviceState glassesState(Map<String, String> s) {
  final tof = s['tof'] == 'ok';
  return PathClearDeviceState(
    connected: true,
    // Wi-Fi is checked through phoneModelReady: phone mode needs it, standalone does not.
    cameraReady: s['cam'] == 'ok',
    tofReady: tof,
    // Firmware 0.2.0 standalone mode is distance-only alerts; there is no on-board model yet.
    standaloneAIReady: tof,
    // The glasses enter phone mode only with Wi-Fi, BLE and this app's heartbeat.
    phoneModelReady: s['mode'] == 'phone',
    currentMode: switch (s['mode']) {
      'phone' => PerceptionMode.full,
      'standalone' => PerceptionMode.standalone,
      _ => null,
    },
  );
}

/// `ssid\npassword`, the Hotspot characteristic payload. Throws on input the firmware rejects.
Uint8List hotspotPayload(String ssid, String password) {
  final s = utf8.encode(ssid), p = utf8.encode(password);
  if (s.isEmpty || s.length > 32 || ssid.contains(';') || ssid.contains('\n')) {
    throw const FormatException(
      'Hotspot name must be 1 to 32 bytes without ; or line breaks.',
    );
  }
  if (p.length > 64 || (p.isNotEmpty && p.length < 8)) {
    throw const FormatException(
      'Hotspot password must be 8 to 64 bytes, or empty for an open network.',
    );
  }
  return Uint8List.fromList([...s, 10, ...p]);
}

/// Clip ID (firmware/clips/NNN.wav, README section 7) for an event; null when no clip says it.
int? glassesPhrase(PathClearEvent e) => switch ((e.type, e.direction)) {
  (PathClearEventType.obstacle, EventDirection.center) => 3,
  (PathClearEventType.person, EventDirection.center) => 5,
  (PathClearEventType.vehicle, EventDirection.center) => 6,
  (PathClearEventType.stairs, EventDirection.center) => 7,
  (PathClearEventType.crosswalk, EventDirection.center) => 8,
  (PathClearEventType.obstacle, EventDirection.left) => 10,
  (PathClearEventType.obstacle, EventDirection.right) => 11,
  (PathClearEventType.pathDirection, EventDirection.left) => 12,
  (PathClearEventType.pathDirection, EventDirection.right) => 13,
  _ => null,
};

abstract interface class GlassesPhrases {
  /// Plays clip [id] on the glasses speaker; false when it was not sent.
  bool playPhrase(int id);
}

abstract interface class GlassesWifiSetup {
  Future<void> sendHotspot(String ssid, String password);
  String? get glassesIp;
  bool get needsGlassesWifi;

  ValueListenable<RangeSample> get distance;
  int? get thresholdMm;

  /// Why the glasses cannot be reached, when the user can fix it; null while simply searching.
  String? get linkProblem;
}

/// Only the live session receives this capability. Demo and offline pages
/// have no access to heartbeat or phrase writes through their preview.
abstract interface class AlertLink implements GlassesWifiSetup {
  Stream<int?> get packets;
  String? get firmware;
  Future<bool> transmit(int id);
}

/// Real glasses over BLE. Wi-Fi carries only the camera stream, at the IP the
/// Status characteristic reports.
class BleDeviceRepository implements PathClearDeviceRepository, AlertLink {
  BleDeviceRepository() {
    unawaited(_run());
  }

  final _packets = StreamController<int?>.broadcast(sync: true);
  @override
  Stream<int?> get packets => _packets.stream;
  @override
  String? get firmware => _status['fw'];

  final _states = StreamController<PathClearDeviceState>.broadcast();
  PathClearDeviceState _state = const PathClearDeviceState();
  Map<String, String> _status = const {};
  ProcessingMode _preference = ProcessingMode.automatic;
  BluetoothDevice? _device;
  BluetoothCharacteristic? _phrase, _threshold, _statusChar, _hotspot;
  Timer? _statusExpiry;
  BluetoothDevice? _paired;
  Completer<void>? _retry;
  bool _writing = false;
  bool _disposed = false;
  Completer<void>? _lost;
  @override
  String? linkProblem;
  @override
  final DistanceMonitor distance = DistanceMonitor();
  @override
  int? get thresholdMm => reportedThreshold(_status);

  @override
  bool get isMock => false;
  @override
  Stream<PathClearDeviceState> get states => _states.stream;
  @override
  Future<PathClearDeviceState> read() async => _state;
  @override
  String? get glassesIp => _status['wifi'] == 'up' && _status['ip'] != '0.0.0.0'
      ? _status['ip']
      : null;
  @override
  bool get needsGlassesWifi => _status['ssid'] == 'PathClear-Glasses';

  void _emit(PathClearDeviceState state) {
    _state = state;
    if (!_disposed) _states.add(state);
  }

  void _receiveStatus(List<int> value) {
    if (_disposed) return;
    _statusExpiry?.cancel();
    // Firmware publishes every five seconds even when nothing changes.
    _statusExpiry = Timer(const Duration(seconds: 12), () {
      if (_lost case final lost? when !lost.isCompleted) lost.complete();
    });
    _status = parseGlassesStatus(utf8.decode(value, allowMalformed: true));
    if (_status['tof'] != 'ok') distance.clear();
    _emit(glassesState(_status));
  }

  // Scan → connect → subscribe → wait for loss → repeat, until disposed.
  Future<void> _run() async {
    while (!_disposed) {
      var retry = const Duration(seconds: 2);
      try {
        await _connectOnce();
        linkProblem = null;
        if (_lost case final lost?) await lost.future;
      } on TimeoutException {
        linkProblem = null; // glasses not in range yet: keep searching
      } catch (_) {
        // Typically a refused permission or Location off (Android 11 and older).
        linkProblem =
            'Bluetooth search failed. Allow the Nearby devices permission for PathClear, and on Android 11 or older turn on Location. Then tap Reconnect glasses.';
        retry = const Duration(seconds: 15); // avoid re-prompting every 2 s
      }
      _statusExpiry?.cancel();
      if (_lost case final lost? when !lost.isCompleted) lost.complete();
      _lost = null;
      final previous = _device;
      _device = null;
      _phrase = _threshold = _statusChar = _hotspot = null;
      _status = const {};
      if (!_disposed) distance.clear();
      _emit(const PathClearDeviceState());
      await previous?.disconnect().catchError((Object _) {});
      if (!_disposed) {
        final retryNow = _retry = Completer<void>();
        await retryNow.future.timeout(retry, onTimeout: () {});
        _retry = null;
      }
    }
  }

  Future<void> _connectOnce() async {
    final adapter = await FlutterBluePlus.adapterState
        .firstWhere((s) => s != BluetoothAdapterState.unknown)
        .timeout(
          const Duration(seconds: 3),
          onTimeout: () => BluetoothAdapterState.unknown,
        );
    if (adapter != BluetoothAdapterState.on) {
      linkProblem =
          'Bluetooth is off. Turn on Bluetooth to connect the glasses.';
      _emit(const PathClearDeviceState());
      await FlutterBluePlus.adapterState
          .where((s) => s == BluetoothAdapterState.on)
          .first;
      linkProblem = null;
    }
    if (_disposed) return;
    // Never transfer an active trial to another pair during reconnection.
    final found = FlutterBluePlus.onScanResults
        .expand((r) => r)
        .where((r) => _paired == null || r.device.remoteId == _paired!.remoteId)
        .first
        .timeout(const Duration(seconds: 10));
    unawaited(
      found.then((_) {}, onError: (Object _) {}),
    ); // awaited below; avoids an unhandled error if startScan throws
    await FlutterBluePlus.startScan(
      withServices: [glassesService],
      timeout: const Duration(seconds: 10),
    );
    final device = (await found).device;
    await FlutterBluePlus.stopScan();
    if (_disposed) return;
    _device = device;
    // FlutterBluePlus License: nonprofit covers personal, research and educational use.
    await device.connect(license: License.nonprofit);
    if (_disposed) {
      await device.disconnect();
      return;
    }
    // Listen only after connecting: the stream starts with the current state.
    final lost = _lost = Completer<void>();
    device.cancelWhenDisconnected(
      device.connectionState.listen((s) {
        if (s == BluetoothConnectionState.disconnected && !lost.isCompleted) {
          lost.complete();
        }
      }),
      delayed: true,
    );
    final chars = {
      for (final s in await device.discoverServices())
        if (s.serviceUuid == glassesService)
          for (final c in s.characteristics) c.characteristicUuid: c,
    };
    _phrase = chars[_phraseUuid];
    _threshold = chars[_thresholdUuid];
    _statusChar = chars[_statusUuid];
    _hotspot = chars[_hotspotUuid];
    final status = _statusChar;
    if (status == null || _phrase == null) {
      throw StateError('Not PathClear firmware');
    }
    _paired = device;
    device.cancelWhenDisconnected(
      status.onValueReceived.listen((bytes) {
        if (!lost.isCompleted) _receiveStatus(bytes);
      }),
    );
    await status.setNotifyValue(true);
    await status.read();
    if (chars[_tofUuid] case final tof?) {
      device.cancelWhenDisconnected(
        tof.onValueReceived.listen((v) {
          if (!_disposed && !lost.isCompleted && _status['tof'] == 'ok') {
            distance.receive(v);
            // ValueNotifier coalesces equal values. Fusion needs every packet.
            _packets.add(distance.value.mm);
          }
        }),
      );
      await tof.setNotifyValue(true);
    }
  }

  @override
  Future<bool> transmit(int id) async {
    final phrase = _phrase;
    final lost = _lost;
    if (_disposed ||
        _writing ||
        phrase == null ||
        lost == null ||
        lost.isCompleted ||
        _preference == ProcessingMode.standalone ||
        !_state.connected ||
        glassesIp == null ||
        !_state.cameraReady ||
        !_state.tofReady ||
        !const {0, 3, 5, 6}.contains(id) ||
        (id != 0 && _state.currentMode != PerceptionMode.full)) {
      return false;
    }
    _writing = true;
    try {
      await phrase.write([id]).timeout(const Duration(seconds: 1));
      return !lost.isCompleted && !_disposed;
    } catch (_) {
      if (!lost.isCompleted) lost.complete();
      return false;
    } finally {
      _writing = false;
    }
  }

  @override
  Future<void> requestMode(ProcessingMode mode) async {
    _preference = mode;
  }

  @override
  Future<void> reconnect() async {
    if (_state.connected) return;

    final adapter = await FlutterBluePlus.adapterState
        .firstWhere((s) => s != BluetoothAdapterState.unknown)
        .timeout(const Duration(seconds: 5));
    if (adapter != BluetoothAdapterState.on) {
      if (defaultTargetPlatform != TargetPlatform.android) {
        throw StateError('Turn on Bluetooth, then tap Connect glasses again.');
      }
      await FlutterBluePlus.turnOn(timeout: 30);
    }

    final device = _device;
    if (_retry case final retry? when !retry.isCompleted) retry.complete();
    if (device != null && device.isConnected) await device.disconnect();

    await _states.stream
        .firstWhere((state) => state.connected)
        .timeout(const Duration(seconds: 45));
  }

  @override
  Future<String> testDevice() async {
    final status = _statusChar;
    if (status == null) throw StateError('Glasses disconnected.');
    await status.read();
    final s = _status;
    String ok(String key) => s[key] == 'ok' ? 'ready' : 'not working';
    return 'Glasses firmware ${s['fw'] ?? 'unknown'}: '
        '${s['mode'] == 'phone' ? 'phone connected mode' : 'standalone mode'}. '
        'Wi-Fi ${s['wifi'] == 'up' ? 'connected to ${s['ssid']} at ${s['ip']}' : 'not connected'}. '
        'Camera ${ok('cam')}. Distance sensor ${ok('tof')}. '
        'Alert distance ${s['thr'] ?? 'unknown'} millimetres.';
  }

  /// Saved on the glasses, so it also applies in standalone mode.
  Future<void> writeThreshold(int mm) async {
    final c = _threshold;
    if (c == null) throw StateError('Glasses disconnected.');
    final v = mm.clamp(300, 3500);
    await c.write([v & 0xff, v >> 8]);
  }

  @override
  Future<void> sendHotspot(String ssid, String password) async {
    final payload = hotspotPayload(ssid, password);
    final c = _hotspot;
    if (c == null) {
      throw StateError('Glasses disconnected or firmware older than 0.2.0.');
    }
    await c.write(payload);
  }

  @override
  void dispose() {
    _disposed = true;
    _statusExpiry?.cancel();
    if (_retry case final retry? when !retry.isCompleted) retry.complete();
    unawaited(_packets.close());
    unawaited(FlutterBluePlus.stopScan().catchError((Object _) {}));
    unawaited(_device?.disconnect().catchError((Object _) {}));
    if (_lost?.isCompleted == false) _lost!.complete();
    unawaited(_states.close());
    distance.dispose();
  }
}

/// Sends the warning distance as the glasses' alert threshold. The other
/// preferences are applied on the phone and need no transfer.
class BleSettingsSyncService implements SettingsSyncService {
  BleSettingsSyncService(this.device);
  final BleDeviceRepository device;
  @override
  bool get isMock => false;
  @override
  Future<DateTime> synchronize(CompanionSettings settings) async {
    await device.writeThreshold(
      (settings.warningDistance.meters * 1000).round(),
    );
    return DateTime.now();
  }
}
