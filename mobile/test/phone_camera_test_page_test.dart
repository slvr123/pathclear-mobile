import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/controllers/app_controller.dart';
import 'package:pathclear/ui/camera_page.dart';
import 'package:pathclear/ui/phone_camera_test_page.dart';
import 'fakes.dart';

void main() {
  testWidgets(
    'phone test starts with phone input, no ESP32 setup, and surfaces errors',
    (tester) async {
      final controller = AppController(
        store: MemoryStore(),
        engine: FakeEngine(),
        speech: FakeSpeech(),
        voiceInput: FakeVoiceInput(),
      );
      await tester.pumpWidget(
        MaterialApp(home: PhoneCameraTestPage(controller: controller)),
      );
      await tester.pumpAndSettle();
      expect(
        tester.state<CameraPageState>(find.byType(CameraPage)).input,
        'Phone',
      );
      expect(find.text('Start camera'), findsOneWidget);
      expect(find.text('Connect ESP32'), findsNothing);
      expect(find.text('Choose a photo'), findsNothing);
      controller.reportError(
        StateError('Camera access denied. Enable camera permission to retry.'),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Camera access denied'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
}
