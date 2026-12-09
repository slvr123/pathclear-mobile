import 'dart:async';
import 'package:flutter/material.dart';
import '../controllers/app_controller.dart';
import '../controllers/device_controller.dart';
import '../controllers/session_controller.dart';
import '../controllers/voice_controller.dart';
import '../model/voice_command.dart';
import '../services/device_platform.dart';
import '../services/esp32_camera.dart';
import 'components.dart';
import 'theme.dart';
import 'voice_bar.dart';
import 'session_pages.dart';
import 'diagnostics_page.dart';

class PathClearApp extends StatelessWidget {
  const PathClearApp({
    super.key,
    required this.controller,
    this.platform,
    this.createRemote,
  });
  final AppController controller;
  final DevicePlatform? platform;
  final Esp32Camera Function()? createRemote;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => MaterialApp(
      title: 'PathClear',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      darkTheme: appTheme(dark: true),
      themeMode: controller.settings.darkMode
          ? ThemeMode.dark
          : ThemeMode.light,
      home: controller.loading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : !controller.storageReady
          ? Scaffold(
              body: SafeArea(
                child: PageBody(
                  children: [
                    const SectionTitle(
                      'Could not load this device',
                      subtitle:
                          'Your saved data is preserved. Retry before making changes.',
                    ),
                    FilledButton(
                      onPressed: controller.load,
                      child: const Text('Retry loading'),
                    ),
                  ],
                ),
              ),
            )
          : controller.settings.onboarded
          ? AppShell(
              controller: controller,
              platform: platform ?? AndroidDevicePlatform(),
              createRemote: createRemote,
            )
          : WelcomePage(controller: controller),
    ),
  );
}

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key, required this.controller});
  final AppController controller;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: PageBody(
            children: [
              const SizedBox(height: 32),
              const Align(
                alignment: Alignment.centerLeft,
                child: CircleAvatar(
                  radius: 38,
                  backgroundColor: yellow,
                  child: Icon(Icons.visibility_outlined, size: 40, color: ink),
                ),
              ),
              const SectionTitle(
                'Your eyewear.\nYour connection.',
                subtitle:
                    'PathClear processes camera images on your phone and speaks through your eyewear audio.',
              ),
              const AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Three steps to begin',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 16),
                    Text(
                      '1. Connect the eyewear camera.\n2. Check your Bluetooth audio.\n3. Start scene analysis.',
                    ),
                  ],
                ),
              ),
              const Text(
                'This prototype describes scene categories. Distance, safe-route guidance and detection of stairs, crosswalks or uneven pavement are not available.',
              ),
              const Text(
                'No account needed. Images are processed on this device.',
              ),
              FilledButton(
                onPressed: controller.saving
                    ? null
                    : () => controller.saveSettings(
                        controller.settings.copyWith(onboarded: true),
                      ),
                child: const Text('Get started'),
              ),
              if (controller.error != null) Text(controller.error!),
            ],
          ),
        ),
      ),
    ),
  );
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.controller,
    required this.platform,
    this.createRemote,
  });
  final AppController controller;
  final DevicePlatform platform;
  final Esp32Camera Function()? createRemote;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int tab = 0;
  late final DeviceController device;
  late final SessionController session;
  late final VoiceController voice;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    device = DeviceController(widget.platform);
    session = SessionController(
      app: widget.controller,
      device: device,
      createRemote: widget.createRemote,
    );
    device.addListener(_deviceChanged);
    widget.controller.onSpeechFailure = () {
      device.invalidateAudio();
      if (session.running) {
        unawaited(
          session.pause(
            reason: 'Speech output failed. Check audio before resuming.',
          ),
        );
      }
    };
    voice = VoiceController(
      input: widget.controller.voiceInput,
      beforeListen: widget.controller.stopSpeech,
      execute: handleVoice,
      onFailure: widget.controller.feedback,
      onActiveChanged: (active) => widget.controller.voiceInputActive = active,
    );
    device.onAction = (action) {
      switch (action) {
        case 'pause':
          unawaited(session.pause());
        case 'repeat':
          unawaited(widget.controller.repeatResult());
        case 'mute':
          unawaited(widget.controller.setVoiceFeedback(false));
        case 'interrupted':
          unawaited(
            session.pause(
              reason:
                  'Session stopped responding. Open PathClear to reconnect.',
            ),
          );
        case 'serviceStopped':
          if (session.running) {
            unawaited(
              session.pause(
                reason: 'Android stopped the session. Resume when ready.',
              ),
            );
          }
      }
    };
    unawaited(device.initialize());
  }

  void _deviceChanged() {
    widget.controller.talkBackActive = device.talkBack;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(device.refresh());
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(voice.cancel());
      if (!session.running) unawaited(widget.controller.stopSpeech());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    device.removeListener(_deviceChanged);
    widget.controller.onSpeechFailure = null;
    voice.dispose();
    session.dispose();
    device.dispose();
    super.dispose();
  }

  Future<void> diagnostics({bool tools = false, bool history = false}) async {
    await voice.cancel();
    await session.pause();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DiagnosticsPage(
          controller: widget.controller,
          device: device,
          toolsInitially: tools,
          historyInitially: history,
        ),
      ),
    );
  }

  Future<void> handleVoice(VoiceCommand command) async {
    final c = widget.controller;
    switch (command) {
      case VoiceCommand.home:
        setState(() => tab = 0);
        await c.feedback('Home.');
      case VoiceCommand.camera:
        setState(() => tab = 1);
        await c.feedback('Device setup.');
      case VoiceCommand.profile:
        setState(() => tab = 2);
        await c.feedback('Settings and help.');
      case VoiceCommand.activity:
        unawaited(diagnostics(history: true));
      case VoiceCommand.connectEsp32:
        await session.connect();
      case VoiceCommand.connectPhone:
        unawaited(diagnostics(tools: true));
      case VoiceCommand.disconnect:
        await session.stop();
        await c.feedback('Session stopped.');
      case VoiceCommand.pause:
        await session.pause();
        await c.feedback('Analysis paused.');
      case VoiceCommand.startAnalysis:
        await session.start();
        if (!session.running) await c.feedback(session.message);
      case VoiceCommand.analyze:
        final previous = c.analyzedAt;
        await session.analyzeOnce();
        if (previous != c.analyzedAt) await c.repeatResult();
      case VoiceCommand.readResult:
        await c.repeatResult();
      case VoiceCommand.connectionStatus:
        await device.refresh();
        await c.feedback(
          '${session.cameraStatus}. ${device.audioStatus}. ${session.status}.',
        );
      case VoiceCommand.checkModel:
        await session.pause();
        await c.verifyModel();
        if (c.analysis?.agreement != null) await c.repeatResult();
      case VoiceCommand.enableFeedback:
        await c.setVoiceFeedback(true);
      case VoiceCommand.mute:
        await c.setVoiceFeedback(false);
      case VoiceCommand.help:
        await c.feedback(voiceHelp);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([device, session]),
    builder: (context, _) {
      final c = widget.controller;
      final page = switch (tab) {
        0 => SessionHome(
          app: c,
          device: device,
          session: session,
          openDevice: () => setState(() => tab = 1),
        ),
        1 => DevicePage(app: c, device: device, session: session),
        _ => SettingsPage(
          app: c,
          device: device,
          openDiagnostics: () => diagnostics(),
        ),
      };
      return Scaffold(
        appBar: AppBar(
          title: const Text(
            'PathClear',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.5),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Column(
                children: [
                  if (c.error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                c.error!,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Read full message',
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) => AlertDialog(
                                title: const Text('PathClear message'),
                                content: SingleChildScrollView(
                                  child: Text(c.error ?? 'Message cleared.'),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Close'),
                                  ),
                                ],
                              ),
                            ),
                            icon: const Icon(Icons.info_outline),
                          ),
                          IconButton(
                            tooltip: 'Dismiss message',
                            onPressed: c.dismissError,
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                  Expanded(child: page),
                  VoiceBar(voice: voice, app: c),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (value) {
            unawaited(voice.cancel());
            setState(() => tab = value);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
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
      );
    },
  );
}
