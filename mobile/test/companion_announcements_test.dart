import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/model/device_state.dart';
import 'package:pathclear/services/companion_device.dart';
import 'package:pathclear/ui/companion_app.dart';
import 'companion_fakes.dart';

bool isLive(WidgetTester tester, String text) => tester
    .getSemantics(find.text(text))
    .getSemanticsData()
    .flagsCollection
    .isLiveRegion;

void main() {
  late CompanionHarness h;
  late SemanticsHandle semantics;

  Future<void> pumpApp(WidgetTester tester) async {
    semantics = tester.ensureSemantics();
    h = CompanionHarness();
    await h.controller.load();
    await tester.pumpWidget(PathClearCompanionApp(controller: h.controller));
    await tester.pumpAndSettle();
  }

  Future<void> tearDownApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
    semantics.dispose();
  }

  Future<void> battery(WidgetTester tester, int? level) async {
    h.device.setBatteryLevel(level);
    await tester.pumpAndSettle();
  }

  const low20 = 'Glasses battery low: 20 percent.';

  testWidgets('battery low announces once per drop to 20 % or below', (
    tester,
  ) async {
    await pumpApp(tester);
    await battery(tester, 21);
    expect(h.controller.notice, isNull);
    await battery(tester, 20);
    expect(find.text(low20), findsOneWidget);
    expect(isLive(tester, low20), true);

    await tester.tap(find.text('Device').last);
    await tester.pumpAndSettle();
    expect(find.text(low20), findsOneWidget);
    expect(isLive(tester, low20), true);

    h.controller.dismissMessage();
    await battery(tester, 15);
    expect(h.controller.notice, isNull);
    await battery(tester, null);
    await battery(tester, 15);
    expect(h.controller.notice, isNull);
    await battery(tester, 25);
    expect(h.controller.notice, isNull);
    await battery(tester, 20);
    expect(h.controller.notice, low20);
    await tearDownApp(tester);
  });

  testWidgets('link lost and regained announce on any tab', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Guidance').last);
    await tester.pumpAndSettle();
    h.device.selectScenario(DemoScenario.disconnected);
    await tester.pumpAndSettle();
    expect(isLive(tester, 'Glasses disconnected.'), true);
    h.device.selectScenario(DemoScenario.connected);
    await tester.pumpAndSettle();
    expect(isLive(tester, 'Glasses reconnected.'), true);
    await tearDownApp(tester);
  });

  testWidgets('operating mode change announces the new mode', (tester) async {
    await pumpApp(tester);
    await h.controller.saveSettings(
      h.controller.settings.copyWith(mode: ProcessingMode.standalone),
    );
    await tester.pumpAndSettle();
    expect(
      isLive(tester, 'Processing mode changed to Standalone Perception.'),
      true,
    );
    await tearDownApp(tester);
  });

  testWidgets('guidance start and stop announce; messages are not mirrored', (
    tester,
  ) async {
    await pumpApp(tester);
    await h.controller.startGuidance();
    await tester.pumpAndSettle();
    expect(isLive(tester, 'Demo guidance started.'), true);

    h.events.stream.add(h.event());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(h.controller.lastGuidance!),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(isLive(tester, h.controller.lastGuidance!), false);

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    await h.controller.stopGuidance();
    await tester.pumpAndSettle();
    expect(isLive(tester, 'Demo guidance stopped.'), true);
    await tearDownApp(tester);
  });

  testWidgets('a shown error does not hide a new announcement', (tester) async {
    await pumpApp(tester);
    h.store.failWrite = true;
    await h.controller.saveSettings(h.controller.settings);
    h.device.selectScenario(DemoScenario.disconnected);
    await tester.pumpAndSettle();
    expect(isLive(tester, h.controller.error!), true);
    expect(isLive(tester, 'Glasses disconnected.'), true);
    await tearDownApp(tester);
  });

  testWidgets('losing the sensor announces the real cause', (tester) async {
    await pumpApp(tester);
    h.device.selectScenario(DemoScenario.sensorUnavailable);
    await tester.pumpAndSettle();
    expect(isLive(tester, 'Distance sensor unavailable.'), true);
    await tearDownApp(tester);
  });

  testWidgets('Home readiness is not a second live region', (tester) async {
    await pumpApp(tester);
    expect(isLive(tester, 'Ready for a demo'), false);
    await tearDownApp(tester);
  });
}
