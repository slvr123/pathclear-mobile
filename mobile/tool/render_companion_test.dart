import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/ui/companion_app.dart';
import 'package:pathclear/model/companion_settings.dart';
import '../test/companion_fakes.dart';

void main() {
  testWidgets('render companion screens for visual review', (tester) async {
    final font = ByteData.sublistView(
      File(const String.fromEnvironment('PREVIEW_FONT')).readAsBytesSync(),
    );
    for (final family in ['Roboto', 'Ahem']) {
      await (FontLoader(family)..addFont(Future.value(font))).load();
    }
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(
            ByteData.sublistView(
              File(
                const String.fromEnvironment('PREVIEW_ICONS'),
              ).readAsBytesSync(),
            ),
          ),
        ))
        .load();
    tester.view.physicalSize = const Size(420, 960);
    tester.view.devicePixelRatio = 1;
    const dark = bool.fromEnvironment('PREVIEW_DARK');
    final h = CompanionHarness(
      settings: const CompanionSettings(onboarded: true, darkMode: dark),
    );
    await h.controller.load();
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: PathClearCompanionApp(controller: h.controller),
      ),
    );
    await tester.pumpAndSettle();
    for (final tab in ['Home', 'Guidance', 'Device', 'Settings']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final bitmap = await boundary.toImage(pixelRatio: 1.5);
        final data = await bitmap.toByteData(format: ui.ImageByteFormat.png);
        final output = File(
          '../artifacts/companion-${tab.toLowerCase()}${dark ? '-dark' : ''}.png',
        );
        await output.parent.create(recursive: true);
        await output.writeAsBytes(data!.buffer.asUint8List());
        bitmap.dispose();
      });
    }
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
