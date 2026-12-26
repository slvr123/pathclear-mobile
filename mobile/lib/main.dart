import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'controllers/companion_controller.dart';
import 'services/companion_audio.dart';
import 'services/companion_device.dart';
import 'services/companion_store.dart';
import 'services/glasses_ble.dart';
import 'services/glasses_guidance.dart';
import 'services/perception_service.dart';
import 'ui/companion_app.dart';
import 'services/session_log.dart';
import 'services/device_platform.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = createCompanionController();
  runApp(PathClearCompanionApp(controller: controller));
  controller.load();
}

/// Android talks to real glasses over BLE; other platforms and `demo: true` use the simulated device.
CompanionController createCompanionController({bool demo = false}) {
  if (!demo && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    final glasses = BleDeviceRepository();
    final perception = GlassesGuidance(glasses);
    return CompanionController(
      store: CompanionPreferencesStore(),
      sessionLog: SessionLog(storage: SharedPreferencesAsync()),
      haptic: (strong) => strong
          ? HapticFeedback.mediumImpact()
          : HapticFeedback.selectionClick(),
      deviceRepository: glasses,
      perception: perception,
      syncService: BleSettingsSyncService(glasses),
      audio: AndroidCompanionAudio(AndroidDevicePlatform()),
    );
  }
  final device = MockDeviceRepository();
  return CompanionController(
    store: CompanionPreferencesStore(),
    deviceRepository: device,
    demoControls: device,
    perception: MockPerceptionService(),
    syncService: MockSettingsSyncService(device),
    audio: AndroidCompanionAudio(AndroidDevicePlatform()),
  );
}
