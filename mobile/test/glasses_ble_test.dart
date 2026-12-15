import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/model/device_state.dart';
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
}
