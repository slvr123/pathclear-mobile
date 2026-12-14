import 'dart:ui' show CheckedState;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/model/companion_settings.dart';
import 'package:pathclear/model/device_state.dart';
import 'package:pathclear/services/perception_service.dart';
import 'package:pathclear/ui/companion_app.dart';
import 'companion_fakes.dart';

Future<void> reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('image testing is discoverable and pauses demo guidance', (
    tester,
  ) async {
    final h = CompanionHarness();
    await h.controller.load();
    await tester.pumpWidget(PathClearCompanionApp(controller: h.controller));
    await h.controller.startGuidance();
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Test model with an image'));
    await tester.tap(find.text('Test model with an image'));
    await tester.pumpAndSettle();
    expect(h.controller.guidanceRunning, false);
    expect(find.text('Choose an image'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(h.controller.guidanceRunning, false);
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
  });
  testWidgets('each status is a separate accessibility focus target', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final h = CompanionHarness();
    await h.controller.load();
    await tester.pumpWidget(PathClearCompanionApp(controller: h.controller));
    await tester.pumpAndSettle();
    final status = tester.getSemantics(
      find.bySemanticsLabel('Glasses, Connected (demo)'),
    );
    expect(status.getSemanticsData().label, 'Glasses, Connected (demo)');
    expect(status.isMergedIntoParent, false);
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
    semantics.dispose();
  });
  testWidgets(
    'default mock demo presents urgent vehicle examples after obstacles',
    (tester) async {
      final h = CompanionHarness(
        perception: MockPerceptionService(),
        clock: DateTime.now,
      );
      await h.controller.load();
      await tester.pumpWidget(PathClearCompanionApp(controller: h.controller));
      await reveal(tester, find.text('Start demo guidance'));
      await tester.tap(find.text('Start demo guidance'));
      await tester.pumpAndSettle();
      expect(h.controller.lastGuidance, contains('Obstacle ahead'));
      await tester.pump(const Duration(seconds: 6));
      expect(h.controller.lastGuidance, contains('Vehicle on your right'));
      await h.controller.stopGuidance();
      await tester.pumpWidget(const SizedBox());
      h.controller.dispose();
      h.events.dispose();
    },
  );
  testWidgets(
    'onboarding, preferences, mode fallback, device demo and sync work together',
    (tester) async {
      final h = CompanionHarness(settings: const CompanionSettings());
      await h.controller.load();
      await tester.pumpWidget(PathClearCompanionApp(controller: h.controller));
      await reveal(tester, find.text('Get started'));
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(find.text('Ready for a demo'), findsOneWidget);
      await reveal(tester, find.text('Start demo guidance'));
      await tester.tap(find.text('Start demo guidance'));
      await tester.pumpAndSettle();
      expect(h.controller.guidanceRunning, true);
      await tester.tap(find.text('Pause demo guidance'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Guidance').last);
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Detailed'));
      await tester.tap(find.text('Detailed').first);
      await tester.pumpAndSettle();
      expect(h.controller.settings.profile, GuidanceProfile.detailed);
      await reveal(tester, find.text('Alert categories'));
      await tester.tap(find.text('Alert categories'));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Vehicle alerts'));
      await tester.tap(find.text('Vehicle alerts'));
      await tester.pumpAndSettle();
      expect(h.controller.settings.vehicleAlerts, false);
      expect(h.controller.settings.profile, GuidanceProfile.custom);

      await tester.tap(find.text('Device').last);
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Synchronize demo settings'));
      await tester.tap(find.text('Synchronize demo settings'));
      await tester.pumpAndSettle();
      expect(h.controller.settingsPending, false);
      await reveal(tester, find.text('Demo scenarios'));
      await tester.tap(find.text('Demo scenarios'));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Phone processing unavailable'));
      await tester.tap(find.text('Phone processing unavailable'));
      await tester.pumpAndSettle();
      expect(h.controller.effectiveMode, PerceptionMode.standalone);
      await reveal(tester, find.text('Glasses disconnected'));
      await tester.tap(find.text('Glasses disconnected'));
      await tester.pumpAndSettle();
      expect(h.controller.ready, false);
      await tester.tap(find.text('Home').last);
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Start demo guidance'));
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Start demo guidance'),
            )
            .onPressed,
        isNull,
      );
      await tester.pumpWidget(const SizedBox());
      h.controller.dispose();
    },
  );

  testWidgets('backgrounding the phone stops demo perception and speech', (
    tester,
  ) async {
    final h = CompanionHarness();
    await h.controller.load();
    await tester.pumpWidget(PathClearCompanionApp(controller: h.controller));
    await h.controller.startGuidance();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpAndSettle();
    expect(h.controller.guidanceRunning, false);
    expect(h.events.stops, greaterThan(0));
    expect(h.audio.stops, greaterThan(0));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
  });

  testWidgets(
    'read failure offers retry and does not expose mutable settings',
    (tester) async {
      final h = CompanionHarness();
      h.store.failRead = true;
      await h.controller.load();
      await tester.pumpWidget(PathClearCompanionApp(controller: h.controller));
      expect(find.text('Retry loading'), findsOneWidget);
      expect(find.text('Start demo guidance'), findsNothing);
      h.store.failRead = false;
      await tester.tap(find.text('Retry loading'));
      await tester.pumpAndSettle();
      expect(find.text('PathClear glasses'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      h.controller.dispose();
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'OS high contrast selects the high-contrast theme, dark=$dark',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(highContrast: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final h = CompanionHarness(
          settings: CompanionSettings(onboarded: true, darkMode: dark),
        );
        await h.controller.load();
        await tester.pumpWidget(
          PathClearCompanionApp(controller: h.controller),
        );
        await tester.pumpAndSettle();
        final scheme = Theme.of(
          tester.element(find.text('Home').last),
        ).colorScheme;
        expect(scheme.brightness, dark ? Brightness.dark : Brightness.light);
        expect(scheme.onSurfaceVariant, scheme.onSurface);
        await tester.pumpWidget(const SizedBox());
        h.controller.dispose();
      },
    );
  }

  testWidgets('every nav tab has a selected icon distinct from its icon', (
    tester,
  ) async {
    final h = CompanionHarness();
    await h.controller.load();
    await tester.pumpWidget(PathClearCompanionApp(controller: h.controller));
    await tester.pumpAndSettle();
    final destinations = tester.widgetList<NavigationDestination>(
      find.byType(NavigationDestination),
    );
    expect(destinations, hasLength(4));
    for (final d in destinations) {
      expect(d.selectedIcon, isA<Icon>(), reason: d.label);
      expect(
        (d.selectedIcon! as Icon).icon,
        isNot((d.icon as Icon).icon),
        reason: d.label,
      );
    }
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
  });

  // Scale 3.0 is best effort (ADR 0004, 1.4.4): it runs and prints failures but never fails.
  for (final highContrast in [false, true]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets(
          'companion screens and subpages have accessible targets at 320px, '
          'scale=$scale, dark=$dark, highContrast=$highContrast',
          (tester) async {
            tester.view.physicalSize = const Size(320, 850);
            tester.view.devicePixelRatio = 1;
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            if (highContrast) {
              tester.platformDispatcher.accessibilityFeaturesTestValue =
                  const FakeAccessibilityFeatures(highContrast: true);
              addTearDown(
                tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
              );
            }
            final semantics = tester.ensureSemantics();
            final failures = <String>[];
            Future<void> checkEveryScrollStep(String page) async {
              final scrollable = find.byType(Scrollable).first;
              for (var step = 0; step < 30; step++) {
                final overflow = tester.takeException();
                if (overflow != null) failures.add('$page: $overflow');
                for (final guideline in [
                  labeledTapTargetGuideline,
                  androidTapTargetGuideline,
                  const MinimumTextContrastGuidelineAAA(),
                ]) {
                  final result = await guideline.evaluate(tester);
                  if (!result.passed) {
                    failures.add('$page step $step: ${result.reason}');
                  }
                }
                final position = tester
                    .state<ScrollableState>(scrollable)
                    .position;
                if (position.pixels >= position.maxScrollExtent) break;
                await tester.drag(scrollable, const Offset(0, -400));
                await tester.pumpAndSettle();
              }
            }

            final h = CompanionHarness(
              settings: CompanionSettings(onboarded: true, darkMode: dark),
            );
            await h.controller.load();
            await tester.pumpWidget(
              PathClearCompanionApp(controller: h.controller),
            );
            await tester.pumpAndSettle();
            for (final tab in ['Home', 'Guidance', 'Device', 'Settings']) {
              await tester.tap(find.text(tab).last);
              await tester.pumpAndSettle();
              await checkEveryScrollStep(tab);
            }
            await tester.tap(find.text('Device').last);
            await tester.pumpAndSettle();
            await reveal(tester, find.text('Device information'));
            await tester.tap(find.text('Device information'));
            await tester.pumpAndSettle();
            await checkEveryScrollStep('Device information');
            await tester.pageBack();
            await tester.pumpAndSettle();
            await tester.tap(find.text('Home').last);
            await tester.pumpAndSettle();
            await reveal(tester, find.text('Choose processing mode'));
            await tester.tap(find.text('Choose processing mode'));
            await tester.pumpAndSettle();
            await reveal(tester, find.text('Automatic'));
            final node = tester.getSemantics(
              find.ancestor(
                of: find.text('Automatic'),
                matching: find.byType(RadioListTile<ProcessingMode>),
              ),
            );
            if (node.getSemanticsData().flagsCollection.isChecked !=
                CheckedState.isTrue) {
              failures.add('Processing mode: Automatic is not checked');
            }
            // Back to the top so every scroll step gets checked.
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, 5000),
            );
            await tester.pumpAndSettle();
            await checkEveryScrollStep('Processing mode');
            final overflow = tester.takeException();
            if (overflow != null) failures.add('Processing mode: $overflow');
            if (scale <= 2) {
              expect(failures, isEmpty, reason: failures.join('\n'));
            } else if (failures.isNotEmpty) {
              // ignore: avoid_print
              print(
                'Best-effort scale=$scale, dark=$dark, '
                'highContrast=$highContrast:\n${failures.join('\n')}',
              );
            }
            await tester.pumpWidget(const SizedBox());
            h.controller.dispose();
            semantics.dispose();
          },
        );
      }
    }
  }
}
