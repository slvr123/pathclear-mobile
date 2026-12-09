import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/controllers/app_controller.dart';
import 'package:pathclear/model/app_data.dart';
import 'package:pathclear/ui/app.dart';
import '../test/fakes.dart';

// Optional design-review renderer; PREVIEW_FONT is a local Roboto TTF path.
void main() {
  testWidgets('render Home, Device and Settings for visual review', (
    tester,
  ) async {
    final font = File(const String.fromEnvironment('PREVIEW_FONT'));
    final loader = FontLoader('Roboto')
      ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
    await loader.load();
    await (FontLoader('Ahem')
          ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync()))))
        .load();
    final icons = File(const String.fromEnvironment('PREVIEW_ICONS'));
    await (FontLoader(
          'MaterialIcons',
        )..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync()))))
        .load();
    tester.view.physicalSize = const Size(420, 960);
    tester.view.devicePixelRatio = 1;
    final app = AppController(
      store: MemoryStore()
        ..settings = const AppSettings(onboarded: true, name: 'Sean'),
      engine: FakeEngine(),
      speech: FakeSpeech(),
    );
    final platform = FakeDevicePlatform()..available = false;
    await app.load();
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: PathClearApp(controller: app, platform: platform),
      ),
    );
    await tester.pumpAndSettle();
    for (final tab in ['Home', 'Device', 'Settings']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final bitmap = await boundary.toImage(pixelRatio: 1.5);
        final data = await bitmap.toByteData(format: ui.ImageByteFormat.png);
        final output = File('../artifacts/build3-${tab.toLowerCase()}.png');
        await output.parent.create(recursive: true);
        await output.writeAsBytes(data!.buffer.asUint8List());
        bitmap.dispose();
      });
    }
    await tester.pumpWidget(const SizedBox());
    app.dispose();
    await platform.close();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
