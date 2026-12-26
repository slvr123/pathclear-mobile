import 'dart:async';
import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import 'components.dart';
import 'companion_components.dart';
import 'companion_device_page.dart';
import 'companion_home.dart';
import 'companion_settings_page.dart';
import 'guidance_preferences_page.dart';
import 'theme.dart';
import 'wearer_pages.dart';

const _title = bool.fromEnvironment('PATHCLEAR_TRIAL')
    ? 'PathClear Test'
    : 'PathClear';

class PathClearCompanionApp extends StatefulWidget {
  const PathClearCompanionApp({super.key, required this.controller});
  final CompanionController controller;
  @override
  State<PathClearCompanionApp> createState() => _CompanionAppState();
}

class _CompanionAppState extends State<PathClearCompanionApp>
    with WidgetsBindingObserver {
  CompanionController get controller => widget.controller;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (controller.settings.onboarded) {
        unawaited(controller.stopGuidance());
      } else {
        controller.stopReading();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => MaterialApp(
      title: _title,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        if (!controller.settings.largeControls) return child!;
        final theme = Theme.of(context);
        const size = Size(64, 72);
        const style = TextStyle(fontSize: 20, fontWeight: FontWeight.w600);
        return Theme(
          data: theme.copyWith(
            filledButtonTheme: FilledButtonThemeData(
              style: theme.filledButtonTheme.style!.copyWith(
                minimumSize: const WidgetStatePropertyAll(size),
                textStyle: const WidgetStatePropertyAll(style),
              ),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: theme.outlinedButtonTheme.style!.copyWith(
                minimumSize: const WidgetStatePropertyAll(size),
                textStyle: const WidgetStatePropertyAll(style),
              ),
            ),
            listTileTheme: const ListTileThemeData(minTileHeight: 80),
            navigationBarTheme: theme.navigationBarTheme.copyWith(height: 88),
          ),
          child: child!,
        );
      },
      theme: companionTheme(),
      darkTheme: companionTheme(dark: true),
      highContrastTheme: companionTheme(highContrast: true),
      highContrastDarkTheme: companionTheme(dark: true, highContrast: true),
      themeMode: controller.settings.darkMode
          ? ThemeMode.dark
          : ThemeMode.light,
      home: controller.loading
          ? Scaffold(
              body: Center(
                child: Semantics(
                  label: 'Loading PathClear preferences',
                  child: const CircularProgressIndicator(),
                ),
              ),
            )
          : !controller.storageReady
          ? Scaffold(
              body: SafeArea(
                child: CompanionBody(
                  controller: controller,
                  children: [
                    const SectionTitle('Preferences could not be loaded'),
                    FilledButton(
                      onPressed: controller.load,
                      child: const Text('Retry loading'),
                    ),
                  ],
                ),
              ),
            )
          : !controller.settings.onboarded
          ? controller.live != null
                ? WearerWelcome(controller)
                : CompanionWelcome(controller: controller)
          : CompanionShell(controller: controller),
    ),
  );
}

class CompanionWelcome extends StatelessWidget {
  const CompanionWelcome({super.key, required this.controller});
  final CompanionController controller;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: CompanionBody(
            controller: controller,
            children: [
              const SizedBox(height: 24),
              const SectionTitle(_title, subtitle: 'Your glasses, your way.'),
              const Text(
                'Choose how your glasses work and what you want to hear.',
              ),
              if (controller.isMock) const DemoNotice(),
              if (controller.live != null)
                const Text(
                  'Stationary test only. Close the other PathClear app first. Connect Bluetooth and camera Wi-Fi on Device, then start live alerts from Home. Offline testing works without glasses.',
                )
              else
                const Text(
                  'Explore the demo or test the model with your phone. Live walking guidance is not available yet.',
                ),
              FilledButton(
                onPressed: controller.busy
                    ? null
                    : () => controller.saveSettings(
                        controller.settings.copyWith(onboarded: true),
                      ),
                child: const Text('Get started'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class CompanionShell extends StatefulWidget {
  const CompanionShell({super.key, required this.controller});
  final CompanionController controller;
  @override
  State<CompanionShell> createState() => _CompanionShellState();
}

class _CompanionShellState extends State<CompanionShell> {
  int tab = 0;

  void selectTab(int value) {
    if (tab != value) widget.controller.stopReading();
    setState(() => tab = value);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final t = c.settings.tr;
    final page = c.live != null
        ? switch (tab) {
            0 => WearerHome(c, selectTab),
            1 => WearerGuidance(c),
            2 => WearerDevice(c),
            _ => WearerSettings(c),
          }
        : switch (tab) {
            0 => CompanionHome(
              controller: c,
              openGuidance: () => selectTab(1),
              openDevice: () => selectTab(2),
            ),
            1 => GuidancePreferencesPage(controller: c),
            2 => CompanionDevicePage(controller: c),
            _ => CompanionSettingsPage(
              controller: c,
              openGuidance: () => selectTab(1),
            ),
          };
    return Scaffold(
      appBar: AppBar(
        actions: [if (c.live != null && c.guidanceRunning) StopAction(c)],
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.route_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Semantics(
                liveRegion: c.guidanceRunning && tab != 0,
                child: Text(
                  c.live != null && c.guidanceRunning
                      ? c.live!.alertsConfirmed
                            ? t('Alerts on', 'Aktibo')
                            : t('Waiting', 'Naghihintay')
                      : _title,
                  semanticsLabel: c.live != null && c.guidanceRunning
                      ? c.localizedReadiness
                      : null,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: KeyedSubtree(key: ValueKey(tab), child: page),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .035),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: selectTab,
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.home_outlined),
                    selectedIcon: const Icon(Icons.home),
                    label: t('Home', 'Simula'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.tune_outlined),
                    selectedIcon: const Icon(Icons.tune),
                    label: t('Guidance', 'Gabay'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.headset_outlined),
                    selectedIcon: const Icon(Icons.headset),
                    label: t('Device', 'Gamit'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.settings_outlined),
                    selectedIcon: const Icon(Icons.settings),
                    label: 'Settings',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
