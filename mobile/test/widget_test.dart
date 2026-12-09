import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/controllers/app_controller.dart';
import 'package:pathclear/ui/app.dart';
import 'fakes.dart';

void main() {
  testWidgets('single-tap onboarding and all tabs work at phone width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = AppController(
      store: MemoryStore(),
      engine: FakeEngine(),
      speech: FakeSpeech(),
    );
    await c.load();
    await tester.pumpWidget(
      PathClearApp(controller: c, platform: FakeDevicePlatform()),
    );
    await tester.scrollUntilVisible(
      find.text('Get started'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Your everyday connection'), findsOneWidget);
    expect(find.text('Location'), findsNothing);
    for (final tab in ['Device', 'Settings', 'Home']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}
