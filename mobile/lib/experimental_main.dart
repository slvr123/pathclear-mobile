// The earlier camera/inference prototype is preserved for separate experiments.
import 'package:flutter/material.dart';
import 'controllers/app_controller.dart';
import 'services/engine.dart';
import 'services/local_store.dart';
import 'services/speech_service.dart';
import 'ui/app.dart';
import 'services/device_platform.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final platform = AndroidDevicePlatform();
  final controller = AppController(
    store: PreferencesStore(),
    engine: createEngine(),
    speech: DeviceSpeech(platform),
  );
  runApp(PathClearApp(controller: controller, platform: platform));
  controller.load();
}
