import 'package:flutter/material.dart';
import 'controllers/companion_controller.dart';
import 'services/companion_audio.dart';
import 'services/companion_device.dart';
import 'services/companion_store.dart';
import 'services/perception_service.dart';
import 'ui/companion_app.dart';
import 'services/device_platform.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = createCompanionController();
  runApp(PathClearCompanionApp(controller: controller));
  controller.load();
}

CompanionController createCompanionController() {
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
