import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/model/companion_settings.dart';
import 'package:pathclear/model/segmentation.dart';
import 'package:pathclear/services/companion_device.dart';
import 'package:pathclear/services/session_log.dart';
import 'package:pathclear/ui/accessible_setup.dart';
import 'package:pathclear/ui/companion_app.dart';
import 'package:pathclear/ui/research_tools.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'companion_fakes.dart';
import 'glasses_guidance_test.dart' show Bench, enabled;

Future<void> tapLabel(WidgetTester t, String text) async {
  final finder = find.text(text);
  await t.scrollUntilVisible(
    finder,
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<(Bench, CompanionHarness)> start(
  WidgetTester t, {
  CompanionSettings settings = enabled,
}) async {
  final b = Bench();
  final h = CompanionHarness(
    device: b.link,
    perception: b.live,
    settings: settings,
  );
  await h.controller.load();
  await t.pumpWidget(PathClearCompanionApp(controller: h.controller));
  await t.pumpAndSettle();
  addTearDown(() async {
    h.controller.dispose();
    h.events.dispose();
    await b.frames.close();
  });
  return (b, h);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'local settings round trip without changing the payload for glasses',
    () {
      const original = CompanionSettings();
      final changed = original.copyWith(
        filipino: true,
        largeControls: true,
        haptics: false,
        saveReports: false,
      );
      expect(changed.devicePayload, original.devicePayload);
      expect(
        CompanionSettings.fromJson(changed.toJson()).toJson(),
        changed.toJson(),
      );
      expect(CompanionSettings.fromJson({}).toJson(), original.toJson());
    },
  );

  test(
    'report retention, timings, CSV escaping, persistence and deletion',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final storage = SharedPreferencesAsync();
      final log = SessionLog(storage: storage, clock: () => DateTime.utc(2026));
      log.begin(TestSource.glasses);
      final bytes = Uint8List(1);
      for (var i = 0; i < 201; i++) {
        log.frame(
          Analysis(
            image: bytes,
            overlay: bytes,
            mask: bytes,
            counts: [1, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            inferenceMs: i,
          ),
        );
      }
      log.connection(false);
      log.connection(true);
      log.alert('obstacle');
      log.finish();
      expect(log.history.single.dropped, 4);
      expect(log.history.single.frames, 201);
      expect(log.history.single.mean, '100.0');
      expect(log.history.single.interruptions, 1);
      expect(log.csv.split('\r\n'), hasLength(201));
      expect(log.csv, contains('alert_command'));
      for (var i = 0; i < 20; i++) {
        log.begin(TestSource.simulation);
        log.alert('demo, "example"');
        log.finish();
      }
      await log.flushed;
      final reopened = SessionLog(storage: storage);
      await reopened.load();
      expect(reopened.history, hasLength(20));
      expect(reopened.csv, contains('"demo, ""example"""'));
      expect(reopened.csv, isNot(contains('glasses')));
      await reopened.clear();
      final empty = SessionLog(storage: storage);
      await empty.load();
      expect(empty.history, isEmpty);
    },
  );

  testWidgets('stop reading cancels speech and ignores late playback errors', (
    t,
  ) async {
    final (_, h) = await start(t, settings: const CompanionSettings());
    final old = h.audio.playback = Completer<void>();
    await tapLabel(t, 'Read introduction');
    await tapLabel(t, 'Stop reading');
    expect(h.audio.stops, 1);
    h.audio.playback = Completer<void>();
    await tapLabel(t, 'Read introduction');
    old.completeError(StateError('old player'));
    await t.pumpAndSettle();
    expect(h.controller.error, isNull);
    expect(find.bySemanticsLabel('Stop reading'), findsOneWidget);
    await tapLabel(t, 'Gamitin ang Filipino');
    expect(h.audio.stops, 2);
    h.audio.playback!.complete();
    await t.pumpAndSettle();
    expect(find.text('Basahin ang panimula'), findsOneWidget);
    h.audio.playback = Completer<void>();
    await tapLabel(t, 'Basahin ang panimula');
    expect(find.bySemanticsLabel('Itigil ang pagbasa'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pumpAndSettle();
    expect(h.audio.stops, 3);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    h.audio.playback!.complete();
    await t.pumpAndSettle();
    expect(find.text('Basahin ang panimula'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'leaving Home or losing Bluetooth stops an outdated status report',
    (t) async {
      final (b, h) = await start(t);
      h.audio.playback = Completer<void>();
      await tapLabel(t, 'Read status aloud');
      await t.tap(find.text('Device').last);
      await t.pumpAndSettle();
      expect(h.audio.stops, 1);
      await tapLabel(t, 'Read device status');
      b.link.selectScenario(DemoScenario.disconnected);
      await t.pumpAndSettle();
      expect(h.audio.stops, 2);
      expect(find.text('Read device status'), findsOneWidget);
      h.audio.playback!.complete();
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Filipino setup reads permission recovery and keeps only one playback control',
    (t) async {
      final (b, h) = await start(t, settings: enabled.copyWith(filipino: true));
      b.link.linkProblem = 'Bluetooth search failed.';
      b.link.selectScenario(DemoScenario.disconnected);
      await t.pumpAndSettle();
      await tapLabel(t, 'Ihanda ang salamin');
      await tapLabel(t, 'Basahin ang hakbang');
      expect(h.audio.spoken.last, startsWith('Hakbang 1 sa 4.'));
      expect(h.audio.spoken.last, contains('Nearby devices'));
      expect(h.audio.spoken.last, contains('Ikonekta muli ang salamin'));
      b.link.linkProblem = null;
      b.link.selectScenario(DemoScenario.connected);
      await t.pumpAndSettle();
      await tapLabel(t, 'Susunod');
      await tapLabel(t, 'Susunod');
      h.audio.playback = Completer<void>();
      await tapLabel(t, 'Basahin ang katayuan');
      expect(h.audio.spoken.last, contains('1.5 metro'));
      expect(find.text('Itigil ang pagbasa'), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('Basahin ang hakbang'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(find.text('Basahin ang hakbang'), findsOneWidget);
      await tapLabel(t, 'Itigil ang pagbasa');
      h.audio.playback!.complete();
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'spoken status gives recovery and device details without private addresses',
    (t) async {
      final (b, h) = await start(t);
      b.link.linkProblem =
          'Bluetooth search failed. Allow Nearby devices. Then tap Reconnect glasses.';
      b.link.selectScenario(DemoScenario.disconnected);
      await t.pumpAndSettle();
      await tapLabel(t, 'Read status aloud');
      expect(h.audio.spoken.last, contains('Nearby devices'));
      expect(h.audio.spoken.last, contains('Reconnect glasses'));
      b.link.linkProblem = null;
      b.link.selectScenario(DemoScenario.connected);
      b.link.setBatteryLevel(null);
      await t.pumpAndSettle();
      await t.tap(find.text('Device').last);
      await t.pumpAndSettle();
      await tapLabel(t, 'Read device status');
      final report = h.audio.spoken.last;
      expect(report, contains('Battery not reported'));
      expect(report, contains('Phone mode'));
      expect(report, contains('1.5 meters'));
      expect(report, contains('speaker unverified'));
      expect(report, isNot(contains(b.link.glassesIp!)));
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('wearer onboarding reaches every step and returns to Home', (
    t,
  ) async {
    final (_, h) = await start(t, settings: const CompanionSettings());
    await tapLabel(t, 'Read introduction');
    expect(h.audio.spoken.single, contains('stationary'));
    await tapLabel(t, 'Set up my glasses');
    await tapLabel(t, 'Read the next steps aloud');
    for (var i = 1; i <= 4; i++) {
      expect(find.textContaining('Step $i of 4'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Step $i of 4')), findsOneWidget);
      if (i > 1) expect(h.audio.spoken.last, startsWith('Step $i of 4.'));
      if (i < 4) await tapLabel(t, 'Next step');
    }
    await tapLabel(t, 'I heard the glasses speaker');
    expect(h.audio.spoken.last, contains('Check the speaker'));
    expect(h.controller.speakerConfirmed, isTrue);
    await tapLabel(t, 'Close setup');
    expect(find.text('Read status aloud'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'active stop stays available on every tab, one frame and command recorded',
    (t) async {
      final (b, h) = await start(t);
      await tapLabel(t, 'Start live alerts');
      b.frame();
      b.send();
      await t.pump();
      b.send();
      b.send();
      b.send();
      await t.pump();
      for (final tab in ['Guidance', 'Device', 'Settings', 'Home']) {
        await t.tap(find.text(tab).last);
        await t.pumpAndSettle();
        expect(find.bySemanticsLabel('Stop phone alerts'), findsOneWidget);
      }
      await t.tap(find.text('Stop'));
      await t.pumpAndSettle();
      expect(b.live.active, isFalse);
      final run = h.controller.log.history.single;
      expect(run.frames, 1);
      expect(run.alerts, 1);
      expect(run.source, TestSource.glasses);
      expect(h.audio.spoken, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'a developer preview records predictions without requesting alerts',
    (t) async {
      final (b, h) = await start(t);
      h.controller.previewLogging(true);
      b.live.preview(true);
      b.frame();
      await t.pump();
      b.live.preview(false);
      h.controller.previewLogging(false);
      final run = h.controller.log.history.single;
      expect(run.source, TestSource.glassesPreview);
      expect(run.frames, 1);
      expect(run.alerts, 0);
      expect(b.link.writes, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'disabling history still allows a live test without storing rows',
    (t) async {
      final (b, h) = await start(
        t,
        settings: enabled.copyWith(saveReports: false),
      );
      await tapLabel(t, 'Start live alerts');
      b.frame();
      await t.pump();
      await t.tap(find.text('Stop'));
      await t.pumpAndSettle();
      expect(h.controller.log.history, isEmpty);
      expect(h.controller.log.current, isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('sensor comparison accepts only fresh hardware readings', (
    t,
  ) async {
    final (b, h) = await start(t);
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: DistanceCheck(h.controller))),
    );
    b.link.monitor.receive([232, 3]);
    await tapLabel(t, 'Take a reading');
    expect(h.controller.log.csv, contains('difference_mm=0'));
    await t.pump(const Duration(seconds: 2));
    await tapLabel(t, 'Take a reading');
    expect(find.textContaining('No fresh reading'), findsOneWidget);
    expect(h.controller.log.history, hasLength(1));
    expect(b.link.writes, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('demo has an audible prefix and cannot issue a glasses command', (
    t,
  ) async {
    final (b, h) = await start(t);
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: ResearchTools(h.controller))),
    );
    await tapLabel(t, 'Demonstration');
    await tapLabel(t, 'Play example · Person ahead.');
    await tapLabel(t, 'End demonstration');
    expect(h.audio.spoken.single, startsWith('Simulation only.'));
    expect(b.link.writes, isEmpty);
    expect(b.urls, isEmpty);
    expect(h.controller.log.history.single.source, TestSource.simulation);
    expect(h.controller.log.history.single.alerts, 1);
    await t.pumpWidget(const SizedBox());
  });

  for (final fil in [false, true]) {
    testWidgets(
      'wearer controls at 200% with large buttons and high contrast, Filipino=$fil',
      (t) async {
        t.view.physicalSize = const Size(320, 850);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = 2;
        t.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(highContrast: true);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
        final semantics = t.ensureSemantics();
        final (_, h) = await start(
          t,
          settings: enabled.copyWith(
            filipino: fil,
            largeControls: true,
            darkMode: fil,
          ),
        );
        expect(
          h.controller.statusSummary,
          contains(fil ? 'salamin' : 'Glasses'),
        );
        for (final label
            in fil
                ? ['Simula', 'Gabay', 'Gamit', 'Settings']
                : ['Home', 'Guidance', 'Device', 'Settings']) {
          await t.tap(find.text(label).last);
          await t.pumpAndSettle();
          final list = find.byType(ListView).first;
          for (var i = 0; i < 16; i++) {
            expect(t.takeException(), isNull);
            await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
            await expectLater(t, meetsGuideline(androidTapTargetGuideline));
            final position = t
                .state<ScrollableState>(find.byType(Scrollable).first)
                .position;
            if (position.pixels >= position.maxScrollExtent) break;
            await t.drag(list, const Offset(0, -440));
            await t.pumpAndSettle();
          }
        }
        await t.pumpWidget(const SizedBox());
        semantics.dispose();
      },
    );
  }
}
