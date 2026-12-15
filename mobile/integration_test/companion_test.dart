import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pathclear/main.dart' as app;
import 'package:pathclear/model/companion_settings.dart';
import 'package:pathclear/model/device_state.dart';
import 'package:pathclear/services/companion_audio.dart';
import 'package:pathclear/services/companion_store.dart';
import 'package:pathclear/services/device_platform.dart';
import 'package:pathclear/ui/companion_app.dart';

Future<void> reveal(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android companion setup, mode fallback, preferences and mock sync',
    (tester) async {
      final preferences = SharedPreferencesAsync();
      final original = await preferences.getString(
        CompanionPreferencesStore.key,
      );
      await preferences.setString(
        CompanionPreferencesStore.key,
        jsonEncode({
          'version': 1,
          'settings': const CompanionSettings().toJson(),
        }),
      );
      final c = app.createCompanionController(demo: true);
      try {
        await c.load();
        await tester.pumpWidget(PathClearCompanionApp(controller: c));
        await tester.pumpAndSettle();
        await reveal(tester, 'Get started');
        await tester.tap(find.text('Get started'));
        await tester.pumpAndSettle();
        expect(find.text('Ready for a demo'), findsOneWidget);
        await reveal(tester, 'Start demo guidance');
        await tester.tap(find.text('Start demo guidance'));
        await tester.pumpAndSettle();
        expect(c.guidanceRunning, true);
        expect(c.lastGuidance, contains('Obstacle ahead'));
        await tester.tap(find.text('Pause demo guidance'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Guidance').last);
        await tester.pumpAndSettle();
        await reveal(tester, 'Detailed');
        await tester.tap(find.text('Detailed').first);
        await tester.pumpAndSettle();
        expect(
          (await CompanionPreferencesStore().read()).profile,
          GuidanceProfile.detailed,
        );
        await tester.tap(find.text('Device').last);
        await tester.pumpAndSettle();
        await reveal(tester, 'Synchronize demo settings');
        await tester.tap(find.text('Synchronize demo settings'));
        await tester.pumpAndSettle();
        expect(c.settingsPending, false);
        await reveal(tester, 'Demo scenarios');
        await tester.tap(find.text('Demo scenarios'));
        await tester.pumpAndSettle();
        await reveal(tester, 'Phone processing unavailable');
        await tester.tap(find.text('Phone processing unavailable'));
        await tester.pumpAndSettle();
        expect(c.effectiveMode, PerceptionMode.standalone);
        await reveal(tester, 'Glasses disconnected');
        await tester.tap(find.text('Glasses disconnected'));
        await tester.pumpAndSettle();
        expect(c.ready, false);
        expect(c.device.batteryLevel, null);
        expect(c.device.lastSync, null);
      } finally {
        await c.stopGuidance();
        await tester.pumpWidget(const SizedBox());
        c.dispose();
        if (original == null) {
          await preferences.remove(CompanionPreferencesStore.key);
        } else {
          await preferences.setString(CompanionPreferencesStore.key, original);
        }
      }
    },
  );
  testWidgets(
    'Android companion reuses offline TTS with an explicit phone test route',
    (tester) async {
      final platform = AndroidDevicePlatform();
      final audio = AndroidCompanionAudio(platform);
      try {
        await audio.speak(
          'PathClear companion emulator speech test. This is a demo.',
          const CompanionSettings(phoneSpeaker: true),
        );
        expect((await platform.status())['phoneTestOutput'], true);
      } finally {
        await audio.stop();
        await platform.setPhoneTestOutput(false);
      }
    },
  );
}
