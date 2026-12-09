import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:pathclear/controllers/app_controller.dart';
import 'package:pathclear/model/app_data.dart';
import 'package:pathclear/services/device_platform.dart';
import 'package:pathclear/services/engine_native.dart';
import 'package:pathclear/services/esp32_camera.dart';
import 'package:pathclear/services/speech_service.dart';
import 'package:pathclear/ui/app.dart';
import '../test/fakes.dart' show MemoryStore;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final platform = AndroidDevicePlatform();
  testWidgets(
    'Android audio refuses missing eyewear and verifies explicit test route',
    (tester) async {
      await platform.setPhoneTestOutput(false);
      final status = await platform.status();
      if (status['available'] != true) {
        await expectLater(
          platform.speak('This must not play on the phone.', .45),
          throwsA(isA<PlatformException>()),
        );
      }
      await platform.setPhoneTestOutput(true);
      expect((await platform.status())['available'], true);
      await platform.speak('PathClear emulator audio test.', .45);
      // ignore: avoid_print
      print('NATIVE_AUDIO_ROUTE_AND_PLAYBACK_COMPLETED');
    },
  );
  testWidgets(
    'real stream and model continue when Android settings covers the app',
    (tester) async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final asset = await rootBundle.load('assets/reference/source_rgb.png');
      final jpeg = img.encodeJpg(
        img.decodePng(asset.buffer.asUint8List())!,
        quality: 95,
      );
      server.listen((request) async {
        request.response.headers.set(
          'content-type',
          'multipart/x-mixed-replace;boundary=frame',
        );
        request.response.add(
          ascii.encode('--frame\r\nContent-Type: image/jpeg\r\n\r\n'),
        );
        request.response.add(jpeg);
        await request.response.close();
      });
      final engine = NativeEngine();
      final app = AppController(
        store: MemoryStore()
          ..settings = const AppSettings(
            onboarded: true,
            automaticSummaries: false,
            cameraAddress: 'http://192.168.1.100:81/stream',
          ),
        engine: engine,
        speech: DeviceSpeech(platform),
      );
      try {
        await app.load();
        await platform.setPhoneTestOutput(true);
        expect((await platform.status())['notificationsAllowed'], true,
          reason: 'Grant POST_NOTIFICATIONS to the emulator app before this unattended test.');
        await tester.pumpWidget(
          PathClearApp(
            controller: app,
            platform: platform,
            createRemote: () => Esp32Camera(
              createClient: () => IOClient(
                HttpClient()
                  ..findProxy = (_) => 'PROXY 127.0.0.1:${server.port}',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Device').last);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Play audio check'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await Scrollable.ensureVisible(
          tester.element(find.text('Play audio check')),
          alignment: .35,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Play audio check'));
        for (
          var i = 0;
          i < 45 && find.text('I heard it').evaluate().isEmpty;
          i++
        ) {
          await tester.pump(const Duration(seconds: 1));
        }
        expect(
          find.text('I heard it'),
          findsOneWidget,
          reason: 'The audio check did not complete.',
        );
        await Scrollable.ensureVisible(
          tester.element(find.text('I heard it')),
          alignment: .35,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('I heard it'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Home').last);
        await tester.pumpAndSettle();
        final start = find.text('Start PathClear');
        expect(
          start,
          findsOneWidget,
          reason:
              'Expected ready Home after audio confirmation. Error: ${app.error}',
        );
        await Scrollable.ensureVisible(tester.element(start), alignment: .35);
        await tester.pumpAndSettle();
        await tester.tap(start);
        for (var i = 0; i < 45 && app.activity.isEmpty; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
        expect(app.activity, isNotEmpty, reason: 'Error: ${app.error}; Native: ${await platform.status()}; UI: ${find.byType(Text).evaluate().map((element) => (element.widget as Text).data).whereType<String>().join(" | ")}');
        final before = app.activity.length;
        // Opens a real Android activity and triggers paused/hidden lifecycle states.
        await platform.openBluetoothSettings();
        // ignore: avoid_print
        print('BACKGROUND_SESSION_CHECK_STARTED');
        await Future<void>.delayed(const Duration(seconds: 20));
        expect(app.activity.length, greaterThan(before));
        // ignore: avoid_print
        print(
          'BACKGROUND_RESULTS_BEFORE=$before; AFTER=${app.activity.length}',
        );
        await platform.stopSession();
        await Future<void>.delayed(const Duration(seconds: 2));
        final stoppedCount = app.activity.length;
        await Future<void>.delayed(const Duration(seconds: 4));
        expect(app.activity.length, stoppedCount);
        final reference = await engine.verifyReference();
        expect(reference.agreement, greaterThanOrEqualTo(.999));
        // ignore: avoid_print
        print(
          'REFERENCE_AGREEMENT=${reference.agreement}; NATIVE_SESSION_STOP_VERIFIED',
        );
      } finally {
        await platform.stopSession();
        await server.close(force: true);
        app.dispose();
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
