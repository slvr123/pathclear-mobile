import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:pathclear/controllers/live_perception_controller.dart';
import 'package:pathclear/model/segmentation.dart';
import 'package:pathclear/services/companion_device.dart';
import 'package:pathclear/services/engine.dart';
import 'package:pathclear/services/glasses_ble.dart';
import 'package:pathclear/ui/companion_app.dart';
import 'package:pathclear/ui/developer_view.dart';
import 'package:pathclear/ui/theme.dart';
import 'companion_fakes.dart';
import 'mjpeg_test.dart' show HangingClient;

class TestGlasses extends MockDeviceRepository implements GlassesWifiSetup {
  @override
  final String glassesIp = '192.168.4.1';
  @override
  final DistanceMonitor distance = DistanceMonitor();
  @override
  int get thresholdMm => 1500;
  @override
  String? get linkProblem => null;
  @override
  Future<void> sendHotspot(String ssid, String password) async =>
      fail('No writes');
  @override
  void dispose() {
    distance.dispose();
    super.dispose();
  }
}

class PreviewEngine implements FrameEngine {
  PreviewEngine({this.classCount = 1});
  final int classCount;
  int? turns;
  @override
  Future<Analysis> analyzeFrame(Uint8List bytes, int quarterTurns) async {
    turns = quarterTurns;
    final upright = img.encodePng(
      img.copyRotate(img.decodeImage(bytes)!, angle: quarterTurns * 90),
    );
    return Analysis(
      image: upright,
      blended: upright,
      overlay: upright,
      mask: Uint8List.fromList(List.generate(classCount, (id) => id)),
      counts: List.generate(classNames.length, (id) => id < classCount ? 1 : 0),
      inferenceMs: 12,
    );
  }

  @override
  void dispose() {}
}

void main() {
  testWidgets(
    'all seven colors fit with the overlay and mask before scrolling',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 780);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final h = CompanionHarness(device: TestGlasses());
      await h.controller.load();
      final client = HangingClient();
      await http.runWithClient(() async {
        await t.pumpWidget(
          MaterialApp(
            theme: companionTheme(),
            home: Scaffold(
              appBar: AppBar(title: const Text('Developer view')),
              body: DeveloperView(
                controller: h.controller,
                offline: false,
                createSession: () => LivePerceptionController(
                  offline: false,
                  engineFactory: () => PreviewEngine(classCount: 7),
                ),
              ),
            ),
          ),
        );
        client.stream.add(img.encodeJpg(img.Image(width: 12, height: 24)));
        await t.pumpAndSettle();
        for (final layer in ['Overlay', 'Mask']) {
          await t.tap(find.text(layer));
          await t.pumpAndSettle();
          for (final size in [const Size(390, 780), const Size(780, 390)]) {
            t.view.physicalSize = size;
            await t.pumpAndSettle();
            final viewport = t.getRect(find.byType(ListView));
            final frame = t.getRect(find.byType(Image));
            expect(viewport.contains(frame.center), isTrue);
            for (final name in classNames.take(7)) {
              final label = t.getRect(find.text('$name 14.3%'));
              expect(
                label.bottom,
                lessThanOrEqualTo(viewport.bottom),
                reason: name,
              );
              expect(
                label.right,
                lessThanOrEqualTo(viewport.right),
                reason: name,
              );
              expect(frame.overlaps(label), isFalse);
            }
            expect(find.textContaining('Stairs'), findsNothing);
          }
        }
        await t.pumpWidget(const SizedBox());
        h.controller.dispose();
      }, () => client);
    },
  );

  testWidgets(
    'sideways MJPEG is upright in Original and passed to the model with the same rotation',
    (t) async {
      final client = HangingClient();
      final source = img.decodePng(
        File('assets/reference/source_rgb.png').readAsBytesSync(),
      )!;
      final bytes = img.encodeJpg(
        img.copyRotate(img.copyResize(source, width: 480), angle: 270),
      );
      final device = TestGlasses();
      final h = CompanionHarness(device: device);
      await h.controller.load();
      final engine = PreviewEngine();
      final session = LivePerceptionController(
        offline: false,
        engineFactory: () => engine,
      );
      await http.runWithClient(() async {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DeveloperView(
                controller: h.controller,
                offline: false,
                createSession: () => session,
              ),
            ),
          ),
        );
        client.stream.add(bytes);
        await t.pump();
        await t.pump();
        for (
          var i = 0;
          i < 25 && t.widget<RawImage>(find.byType(RawImage)).image == null;
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await t.pump();
        }
        final raw = t.widget<RawImage>(find.byType(RawImage)).image!;
        expect((raw.width, raw.height), (240, 480));
        final rotation = find.ancestor(
          of: find.byType(RawImage),
          matching: find.byType(RotatedBox),
        );
        expect(t.widget<RotatedBox>(rotation).quarterTurns, 1);
        expect(engine.turns, 1);
        final size = t.getSize(rotation);
        expect(size.width / size.height, closeTo(2, .01));
        await t.tap(find.text('Overlay'));
        await t.pumpAndSettle();
        expect(find.text('Road 100.0%'), findsOneWidget);
        await t.tap(find.text('Pause'));
        await t.pumpAndSettle();
        expect(client.closed, isTrue);
        expect(find.textContaining('Paused'), findsOneWidget);
        await t.tap(find.text('Mask'));
        await t.pumpAndSettle();
        expect(
          t.widget<Image>(find.byType(Image)).semanticLabel,
          'Mask of the analyzed frame',
        );
        device.distance.receive([220, 5]);
        await t.drag(find.byType(ListView), const Offset(0, -550));
        await t.pumpAndSettle();
        expect(find.text('1.500 m'), findsNWidgets(2));
        await t.pump(const Duration(seconds: 1));
        expect(find.text('Stale'), findsOneWidget);
        expect(h.audio.spoken, isEmpty);
        await t.pumpWidget(const SizedBox());
        h.controller.dispose();
      }, () => client);
    },
  );

  testWidgets('Device has both entries, Settings keeps the independent tests', (
    t,
  ) async {
    final h = CompanionHarness(device: TestGlasses());
    await h.controller.load();
    await t.pumpWidget(PathClearCompanionApp(controller: h.controller));
    await h.controller.startGuidance();
    await t.tap(find.text('Device').last);
    await t.pumpAndSettle();
    expect(find.text('Developer view'), findsOneWidget);
    await t.tap(find.text('Offline testing'));
    await t.pumpAndSettle();
    expect(h.controller.guidanceRunning, isFalse);
    expect(find.textContaining('Sample image'), findsOneWidget);
    expect(find.byType(DeveloperView), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    expect(find.text('Test with phone camera'), findsOneWidget);
    expect(find.text('Test model with an image'), findsOneWidget);
    expect(find.text('Test with glasses camera'), findsNothing);
    await t.pumpWidget(const SizedBox());
    h.controller.dispose();
  });

  testWidgets(
    'offline is isolated even with a connected device, accessible at 200% text',
    (t) async {
      t.view.physicalSize = const Size(320, 850);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = t.ensureSemantics();
      final device = TestGlasses();
      final h = CompanionHarness(device: device);
      await h.controller.load();
      final session = LivePerceptionController(
        offline: true,
        engineFactory: PreviewEngine.new,
        camera: (_) => fail('No network'),
      );
      await t.pumpWidget(
        MaterialApp(
          theme: companionTheme(highContrast: true),
          home: Scaffold(
            body: DeveloperView(
              controller: h.controller,
              offline: true,
              createSession: () => session,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      device.distance.receive([220, 5]);
      for (var i = 0; i < 12; i++) {
        expect(t.takeException(), isNull);
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        expect(find.text('1.500 m'), findsNothing);
        if (find.text('Not in use').evaluate().length == 2) break;
        await t.drag(find.byType(ListView), const Offset(0, -360));
        await t.pumpAndSettle();
      }
      expect(find.text('Not in use'), findsNWidgets(2));
      expect(h.audio.spoken, isEmpty);
      expect(h.events.starts, 0);
      await t.pumpWidget(const SizedBox());
      h.controller.dispose();
      semantics.dispose();
    },
  );
}
