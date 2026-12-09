import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/controllers/app_controller.dart';
import 'package:pathclear/model/app_data.dart';
import 'package:pathclear/ui/app.dart';
import 'fakes.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'three screens fit large text and expose labeled controls, dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.8;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        final platform = FakeDevicePlatform()..available = false;
        final app = AppController(
          store: MemoryStore()
            ..settings = AppSettings(onboarded: true, darkMode: dark),
          engine: FakeEngine(),
          speech: FakeSpeech(),
        );
        await app.load();
        await tester.pumpWidget(
          PathClearApp(controller: app, platform: platform),
        );
        await tester.pumpAndSettle();
        for (final tab in ['Home', 'Device', 'Settings']) {
          await tester.tap(find.text(tab).last);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'Overflow on $tab');
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await tester.drag(find.byType(ListView).first, const Offset(0, -350));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow after scrolling $tab',
          );
        }
        await tester.pumpWidget(const SizedBox());
        app.dispose();
        await platform.close();
        semantics.dispose();
      },
    );
  }
}
