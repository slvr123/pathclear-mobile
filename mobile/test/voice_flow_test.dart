import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:pathclear/controllers/app_controller.dart';
import 'package:pathclear/model/app_data.dart';
import 'package:pathclear/services/esp32_camera.dart';
import 'package:pathclear/ui/app.dart';
import 'fakes.dart';

void main() {
  testWidgets(
    'spoken command connects stream, analyzes frame, speaks result and stops',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = MemoryStore()
        ..settings = const AppSettings(
          name: 'Sean',
          onboarded: true,
          voiceEnabled: true,
          cameraAddress: 'http://192.168.1.7:81/stream',
        );
      final input = FakeVoiceInput(), speech = FakeSpeech();
      final app = AppController(
        store: store,
        engine: FakeEngine(),
        speech: speech,
        voiceInput: input,
      );
      await app.load();
      final jpeg = img.encodeJpg(img.Image(width: 8, height: 4));
      var requests = 0;
      await tester.pumpWidget(
        PathClearApp(
          controller: app,
          platform: FakeDevicePlatform(),
          createRemote: () => Esp32Camera(
            createClient: () => MockClient((request) async {
              requests++;
              return http.Response.bytes(
                [
                  ...ascii.encode(
                    '--frame\r\nContent-Type: image/jpeg\r\n\r\n',
                  ),
                  ...jpeg,
                ],
                200,
                headers: {
                  'content-type': 'multipart/x-mixed-replace;boundary=frame',
                },
              );
            }),
          ),
        ),
      );
      Future<void> say(String words) async {
        await tester.tap(find.text('Voice command'));
        await tester.pumpAndSettle();
        expect(find.text('Stop listening'), findsOneWidget);
        input.result!(words, true);
        await tester.pumpAndSettle();
        for (
          var i = 0;
          i < 40 && find.text('Voice command').evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(
          find.text('Voice command'),
          findsOneWidget,
          reason:
              'Command $words did not complete; ${app.error}; feedback ${speech.spoken}',
        );
      }

      await say('connect camera');
      expect(app.error, isNull);
      expect(requests, 1);
      expect(
        speech.spoken.any((text) => text.contains('Camera image received')),
        true,
        reason:
            'Feedback received: ${speech.spoken}; enabled: ${app.settings.voiceEnabled}',
      );
      await say('analyze frame');
      expect(requests, 2);
      expect(app.source, 'Eyewear camera');
      expect(app.activity.length, 1);
      expect(
        speech.spoken.any((text) => text.contains('Image contains road')),
        true,
      );
      await say('stop camera');
      expect(speech.spoken.last, 'Session stopped.');
      await say('mute');
      expect(app.settings.voiceEnabled, false);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );
}
