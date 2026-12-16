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

const _title = bool.fromEnvironment('PATHCLEAR_TRIAL')
    ? 'PathClear Test'
    : 'PathClear';

class PathClearCompanionApp extends StatelessWidget {
  const PathClearCompanionApp({super.key, required this.controller});
  final CompanionController controller;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => MaterialApp(
      title: _title,
      debugShowCheckedModeBanner: false,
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
          ? CompanionWelcome(controller: controller)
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

class _CompanionShellState extends State<CompanionShell>
    with WidgetsBindingObserver {
  int tab = 0;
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
      unawaited(widget.controller.stopGuidance());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void selectTab(int value) => setState(() => tab = value);
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final page = switch (tab) {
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
            const Flexible(
              child: Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis),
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
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.tune_outlined),
                    selectedIcon: Icon(Icons.tune),
                    label: 'Guidance',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.headset_outlined),
                    selectedIcon: Icon(Icons.headset),
                    label: 'Device',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings),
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
