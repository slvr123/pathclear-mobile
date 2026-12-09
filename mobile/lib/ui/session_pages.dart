import 'package:flutter/material.dart';
import '../controllers/app_controller.dart';
import '../controllers/device_controller.dart';
import '../controllers/session_controller.dart';
import '../model/voice_command.dart';
import '../services/esp32_camera.dart';
import 'components.dart';
import 'theme.dart';

class SessionHome extends StatelessWidget {
  const SessionHome({
    super.key,
    required this.app,
    required this.device,
    required this.session,
    required this.openDevice,
  });
  final AppController app;
  final DeviceController device;
  final SessionController session;
  final VoidCallback openDevice;
  @override
  Widget build(BuildContext context) => PageBody(
    children: [
      SectionTitle(
        app.settings.name.isEmpty
            ? 'Your everyday connection'
            : 'Hello, ${app.settings.name}.',
        subtitle: 'Set up your eyewear. Start when you are ready.',
      ),
      AppCard(
        dark: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.visibility_outlined, color: yellow, size: 28),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'EYEWEAR SESSION',
                    style: TextStyle(
                      color: yellow,
                      fontSize: 13,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              session.status,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w700,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              session.message,
              style: const TextStyle(color: Color(0xffd6e7e2), height: 1.5),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: yellow,
                  foregroundColor: ink,
                ),
                onPressed: session.connecting
                    ? () => session.stop()
                    : session.running
                    ? () => session.pause()
                    : !device.ready || app.settings.cameraAddress.isEmpty
                    ? openDevice
                    : session.start,
                icon: Icon(
                  session.running
                      ? Icons.pause
                      : session.connecting
                      ? Icons.close
                      : Icons.play_arrow,
                ),
                label: Text(
                  session.running
                      ? 'Pause analysis'
                      : session.connecting
                      ? 'Cancel connection'
                      : !device.ready || app.settings.cameraAddress.isEmpty
                      ? 'Set up eyewear'
                      : session.phase == SessionPhase.paused ||
                            session.phase == SessionPhase.interrupted
                      ? 'Resume analysis'
                      : 'Start PathClear',
                ),
              ),
            ),
          ],
        ),
      ),
      AppCard(
        child: Column(
          children: [
            _StatusLine(
              icon: Icons.videocam_outlined,
              title: 'Camera',
              detail: session.cameraStatus,
            ),
            const Divider(height: 28),
            _StatusLine(
              icon: Icons.headphones_outlined,
              title: 'Audio',
              detail: device.audioStatus,
            ),
          ],
        ),
      ),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          OutlinedButton.icon(
            onPressed: app.repeatResult,
            icon: const Icon(Icons.replay),
            label: const Text('Repeat result'),
          ),
          OutlinedButton.icon(
            onPressed: app.saving
                ? null
                : () => app.setVoiceFeedback(!app.settings.voiceEnabled),
            icon: Icon(
              app.settings.voiceEnabled
                  ? Icons.volume_off_outlined
                  : Icons.volume_up_outlined,
            ),
            label: Text(
              app.settings.voiceEnabled ? 'Mute feedback' : 'Enable feedback',
            ),
          ),
        ],
      ),
      if (app.lastMessage != null)
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Latest feedback',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(app.lastMessage!),
              const SizedBox(height: 8),
              const Text(
                'Check Audio status to confirm output is available.',
                style: TextStyle(fontSize: 14),
              ),
            ],
          ),
        ),
      if (session.running ||
          session.phase == SessionPhase.paused ||
          session.phase == SessionPhase.interrupted)
        TextButton.icon(
          onPressed: session.stop,
          icon: const Icon(Icons.stop_circle_outlined),
          label: const Text('End session'),
        ),
      const Text(
        'Scene descriptions only. This prototype does not measure distance or determine a safe walking route.',
        style: TextStyle(fontSize: 14),
      ),
    ],
  );
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.icon,
    required this.title,
    required this.detail,
  });
  final IconData icon;
  final String title, detail;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ExcludeSemantics(
        child: Icon(
          icon,
          color: Theme.of(context).colorScheme.primary,
          size: 26,
        ),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            Text(
              detail,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ],
  );
}

class DevicePage extends StatefulWidget {
  const DevicePage({
    super.key,
    required this.app,
    required this.device,
    required this.session,
  });
  final AppController app;
  final DeviceController device;
  final SessionController session;
  @override
  State<DevicePage> createState() => _DevicePageState();
}

class _DevicePageState extends State<DevicePage> {
  late final address = TextEditingController(
    text: widget.app.settings.cameraAddress,
  );
  String? saved;
  @override
  void dispose() {
    address.dispose();
    super.dispose();
  }

  Future<void> save() async {
    try {
      cameraFrameUri(address.text);
      await widget.session.stop();
      final ok = await widget.app.saveSettings(
        widget.app.settings.copyWith(cameraAddress: address.text.trim()),
      );
      if (mounted) setState(() => saved = ok ? 'Camera address saved.' : null);
    } catch (error) {
      widget.app.reportError(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.device, s = widget.session, c = widget.app;
    return PageBody(
      children: [
        const SectionTitle(
          'Connect your eyewear',
          subtitle:
              'Camera and audio connect separately. Check both before starting.',
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StatusLine(
                icon: Icons.videocam_outlined,
                title: '01 · CAMERA',
                detail: s.cameraStatus,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: address,
                enabled: !s.occupied,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Camera stream address',
                  hintText: 'http://192.168.1.100:81/stream',
                  helperText: 'Use the address supplied by your eyewear.',
                  helperMaxLines: 3,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: s.occupied || c.saving ? null : save,
                    child: const Text('Save address'),
                  ),
                  FilledButton(
                    onPressed: s.occupied || c.settings.cameraAddress.isEmpty
                        ? null
                        : s.connect,
                    child: const Text('Check camera'),
                  ),
                ],
              ),
              if (saved != null) Text(saved!),
              if (s.receivedAt != null)
                Text(
                  'Last image received ${s.frameAge} seconds ago. Camera capture time is not supplied.',
                ),
              if (s.occupied)
                TextButton(onPressed: s.stop, child: const Text('Stop camera')),
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StatusLine(
                icon: Icons.headphones_outlined,
                title: '02 · AUDIO',
                detail: d.audioStatus,
              ),
              const SizedBox(height: 12),
              Text(d.outputName),
              const SizedBox(height: 8),
              const Text(
                'Pair the temple speaker or bone-conduction headset in Android Bluetooth settings.',
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: s.running ? null : d.openSettings,
                    child: const Text('Bluetooth settings'),
                  ),
                  TextButton(
                    onPressed: d.refresh,
                    child: const Text('Refresh audio'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: !d.available || d.testing || s.running
                      ? null
                      : () => d.testAudio(c.settings.speechRate),
                  icon: const Icon(Icons.volume_up_outlined),
                  label: Text(
                    d.testing ? 'Playing audio check...' : 'Play audio check',
                  ),
                ),
              ),
              if (d.testPlayed && !d.confirmed) ...[
                const SizedBox(height: 12),
                const Text(
                  'Did you hear the phrase through your intended speaker?',
                ),
                FilledButton(
                  onPressed: d.confirmAudio,
                  child: const Text('I heard it'),
                ),
                TextButton(
                  onPressed: () => d.testAudio(c.settings.speechRate),
                  child: const Text('Try again'),
                ),
              ],
              if (d.confirmed)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'Audio check confirmed. Repeat this check if the output changes.',
                  ),
                ),
              if (d.error != null) Text(d.error!),
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Voice input',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Text(
                d.bluetoothMic
                    ? 'Android reports a Bluetooth microphone. Test a command to verify recognition.'
                    : 'No Bluetooth microphone is currently reported. A speaker alone does not provide voice input.',
              ),
              const SizedBox(height: 10),
              const Text(
                'Tap Voice command for each command. English recognition is requested on-device; offline availability depends on the installed speech service. A wake phrase and physical button are not configured.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.app,
    required this.device,
    required this.openDiagnostics,
  });
  final AppController app;
  final DeviceController device;
  final VoidCallback openDiagnostics;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final name = TextEditingController(text: widget.app.settings.name);
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.app, settings = c.settings;
    return PageBody(
      children: [
        const SectionTitle(
          'Make it work for you',
          subtitle:
              'Voice, appearance and help. Everything is saved on this phone.',
        ),
        AppCard(
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Voice feedback'),
                subtitle: const Text('Mute or enable PathClear speech.'),
                value: settings.voiceEnabled,
                onChanged: c.saving ? null : c.setVoiceFeedback,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Automatic scene summaries'),
                subtitle: const Text(
                  'Speak updates during analysis. Repeat remains available.',
                ),
                value: settings.automaticSummaries,
                onChanged: c.saving
                    ? null
                    : (v) => c.saveSettings(
                        settings.copyWith(automaticSummaries: v),
                      ),
              ),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Speech speed'),
              ),
              Slider(
                value: settings.speechRate,
                min: .25,
                max: .75,
                divisions: 5,
                label: '${(settings.speechRate * 200).round()}%',
                semanticFormatterCallback: (v) =>
                    '${(v * 200).round()} percent speech speed',
                onChanged: c.saving
                    ? null
                    : (v) => c.saveSettings(settings.copyWith(speechRate: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Reduce speech overlap with TalkBack'),
                subtitle: const Text(
                  'Suppress automatic scene summaries while touch exploration is enabled. Explicit commands still speak.',
                ),
                value: settings.quietWithTalkBack,
                onChanged: c.saving
                    ? null
                    : (v) => c.saveSettings(
                        settings.copyWith(quietWithTalkBack: v),
                      ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dark appearance'),
                value: settings.darkMode,
                onChanged: c.saving
                    ? null
                    : (v) => c.saveSettings(settings.copyWith(darkMode: v)),
              ),
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your name',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: name,
                maxLength: 40,
                decoration: const InputDecoration(labelText: 'Name (optional)'),
              ),
              OutlinedButton(
                onPressed: c.saving
                    ? null
                    : () => c.saveSettings(
                        settings.copyWith(name: name.text.trim()),
                      ),
                child: const Text('Save name'),
              ),
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Commands & help',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              const Text(voiceHelp),
              TextButton(
                onPressed: () => c.feedback(voiceHelp),
                child: const Text('Read help aloud'),
              ),
              const Divider(),
              const Text(
                'While a session is running, use the Android notification to pause, repeat or mute. Start and resume from the app. Ending the app task ends the session.',
              ),
              const SizedBox(height: 12),
              const Text(
                'If the camera disconnects, check Wi-Fi and its address, then resume. If audio changes, repeat the audio check. The app never reconnects and resumes analysis without your action.',
              ),
            ],
          ),
        ),
        OutlinedButton.icon(
          onPressed: widget.openDiagnostics,
          icon: const Icon(Icons.tune),
          label: const Text('Diagnostics & testing'),
        ),
        const Text(
          'Opening Diagnostics pauses the eyewear session. It contains the model check, photo and phone-camera tools, and recent results.',
          style: TextStyle(fontSize: 14),
        ),
      ],
    );
  }
}
