import 'package:flutter/material.dart';
import '../controllers/app_controller.dart';
import '../model/app_data.dart';
import '../model/segmentation.dart';
import '../services/engine.dart';
import '../services/local_store.dart';
import '../services/speech_service.dart';
import 'camera_page.dart';

/// Only forwards completed frames to the optional session recorder.
class PhoneCameraTestPage extends StatefulWidget {
  const PhoneCameraTestPage({super.key, this.controller, this.onResult});
  final ValueChanged<Analysis>? onResult;
  final AppController? controller;
  @override
  State<PhoneCameraTestPage> createState() => _PhoneCameraTestPageState();
}

class _PhoneCameraTestPageState extends State<PhoneCameraTestPage> {
  late final AppController controller;
  @override
  void initState() {
    super.initState();
    controller =
        widget.controller ??
        AppController(
          store: _SessionStore(),
          engine: createEngine(),
          speech: _SilentSpeech(),
        );
    controller.load();
  }

  @override
  void dispose() {
    if (widget.controller == null) controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Phone camera')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (_, _) => CameraPage(
          controller: controller,
          phoneOnly: true,
          onResult: widget.onResult,
        ),
      ),
    ),
  );
}

class _SessionStore implements LocalStore {
  @override
  Future<({AppSettings settings, List<ActivityEntry> activity})> read() async =>
      (settings: const AppSettings(), activity: <ActivityEntry>[]);
  @override
  Future<void> write(
    AppSettings settings,
    List<ActivityEntry> activity,
  ) async {}
}

class _SilentSpeech implements SpeechService {
  @override
  Future<void> speak(String text, {double rate = .45}) async {}
  @override
  Future<void> stop() async {}
}
