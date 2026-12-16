import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/model/device_state.dart';
import 'package:pathclear/model/pathclear_event.dart';
import 'package:pathclear/services/glasses_ble.dart';

void main() {
  test('status text maps to device state', () {
    final s = parseGlassesStatus(
      'mode=phone;ip=192.168.43.57;wifi=up;ssid=My;Phone;cam=ok;tof=ok;thr=1500;fw=0.2.0',
    );
    expect(s['ip'], '192.168.43.57');
    expect(s['fw'], '0.2.0');
    final state = glassesState(s);
    expect(state.connected, true);
    expect(state.cameraReady, true);
    expect(state.phoneModelReady, true);
    expect(state.currentMode, PerceptionMode.full);
    expect(state.resolve(ProcessingMode.automatic), PerceptionMode.full);
  });

  test('standalone glasses without Wi-Fi stay ready for standalone', () {
    final state = glassesState(
      parseGlassesStatus('mode=standalone;ip=0.0.0.0;wifi=down;cam=ok;tof=ok'),
    );
    expect(state.cameraReady, true);
    expect(state.currentMode, PerceptionMode.standalone);
    expect(state.phoneModelReady, false);
    expect(state.resolve(ProcessingMode.automatic), PerceptionMode.standalone);
  });

  test('old firmware status without new keys is not ready', () {
    final state = glassesState(
      parseGlassesStatus('mode=standalone;ip=1.2.3.4;tof=ok;thr=1500'),
    );
    expect(state.cameraReady, false);
    expect(state.tofReady, true);
  });

  test('hotspot payload matches the firmware rules', () {
    expect(hotspotPayload('Phone', 'password1'), [
      ...'Phone'.codeUnits,
      10,
      ...'password1'.codeUnits,
    ]);
    expect(hotspotPayload('Open', ''), [...'Open'.codeUnits, 10]);
    expect(() => hotspotPayload('', 'password1'), throwsFormatException);
    expect(() => hotspotPayload('a;b', 'password1'), throwsFormatException);
    expect(() => hotspotPayload('x' * 33, 'password1'), throwsFormatException);
    expect(() => hotspotPayload('Phone', 'short'), throwsFormatException);
    expect(() => hotspotPayload('Phone', 'p' * 65), throwsFormatException);
  });
  test('ToF reading is little-endian millimetres, 0xFFFF is no reading', () {
    expect(tofMillimetres([0xdc, 0x05]), 1500);
    expect(tofMillimetres([0xff, 0xff]), isNull);
    expect(tofMillimetres([1]), isNull);
  });

  test('events map to the clip that says them (firmware README section 7)', () {
    int? id(PathClearEventType t, EventDirection d) => glassesPhrase(
      PathClearEvent(
        type: t,
        direction: d,
        source: PerceptionSource.phone,
        timestamp: DateTime(2026),
      ),
    );
    const c = EventDirection.center,
        l = EventDirection.left,
        r = EventDirection.right;
    expect(id(PathClearEventType.obstacle, c), 3);
    expect(id(PathClearEventType.person, c), 5);
    expect(id(PathClearEventType.vehicle, c), 6);
    expect(id(PathClearEventType.stairs, c), 7);
    expect(id(PathClearEventType.crosswalk, c), 8);
    expect(id(PathClearEventType.obstacle, l), 10);
    expect(id(PathClearEventType.obstacle, r), 11);
    expect(id(PathClearEventType.pathDirection, l), 12);
    expect(id(PathClearEventType.pathDirection, r), 13);
    expect(id(PathClearEventType.vehicle, r), null);
    expect(id(PathClearEventType.obstacle, EventDirection.unknown), null);
    expect(id(PathClearEventType.systemStatus, c), null);
  });
}
