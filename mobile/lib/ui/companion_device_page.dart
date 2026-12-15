import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import '../services/companion_device.dart';
import '../services/esp32_camera.dart';
import 'components.dart';
import 'companion_components.dart';

class CompanionDevicePage extends StatelessWidget {
  const CompanionDevicePage({super.key, required this.controller});
  final CompanionController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller, d = c.device, wifi = c.wifiSetup;
    final demo = c.deviceRepository.isMock ? ' (demo)' : '';
    final label = c.deviceRepository.isMock ? 'demo glasses' : 'glasses';
    String status(bool ready) => !d.connected
        ? 'Unknown'
        : ready
        ? 'Ready$demo'
        : 'Unavailable';
    return CompanionBody(
      controller: c,
      children: [
        const SectionTitle('Device'),
        if (c.isMock) const DemoNotice(),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DeviceStatusLine(
                'Connection',
                d.connected
                    ? 'Connected$demo'
                    : wifi == null
                    ? 'Disconnected'
                    : wifi.linkProblem ?? 'Searching over Bluetooth',
              ),
              if (wifi != null)
                DeviceStatusLine(
                  'Glasses Wi-Fi',
                  wifi.glassesIp == null
                      ? 'Not connected'
                      : 'Connected, address ${wifi.glassesIp}',
                ),
              DeviceStatusLine(
                'Battery',
                d.batteryLevel == null ? 'Unknown' : '${d.batteryLevel}%$demo',
              ),
              DeviceStatusLine('Camera', status(d.cameraReady)),
              DeviceStatusLine('ToF distance sensor', status(d.tofReady)),
              DeviceStatusLine(
                c.deviceRepository.isMock
                    ? 'Last demo synchronization'
                    : 'Last synchronization',
                d.lastSync == null
                    ? 'Not synchronized'
                    : '${MaterialLocalizations.of(context).formatShortDate(d.lastSync!)} ${TimeOfDay.fromDateTime(d.lastSync!).format(context)}',
              ),
              Text(
                c.settingsPending
                    ? 'Settings ready to sync.'
                    : 'Settings synced$demo.',
              ),
            ],
          ),
        ),
        if (wifi != null && d.connected && wifi.glassesIp != null)
          GlassesPreview(ip: wifi.glassesIp!, distanceMm: wifi.distanceMm),
        FilledButton(
          onPressed: c.busy ? null : c.reconnect,
          child: Text('Reconnect $label'),
        ),
        OutlinedButton(
          onPressed: c.busy || !d.connected ? null : c.testDevice,
          child: Text('Test $label'),
        ),
        OutlinedButton(
          onPressed: c.busy || !d.connected ? null : c.synchronize,
          child: Text(
            c.deviceRepository.isMock
                ? c.syncing
                      ? 'Synchronizing demo settings...'
                      : 'Synchronize demo settings'
                : c.syncing
                ? 'Sending warning distance...'
                : 'Send warning distance to glasses',
          ),
        ),
        if (wifi != null) HotspotForm(controller: c, enabled: d.connected),
        TextButton(
          onPressed: () => openCompanionPage(
            context,
            c,
            'Device information',
            () => DeviceInformationPage(controller: c),
          ),
          child: const Text('Device information'),
        ),
        if (c.demoControls != null)
          ExpansionTile(
            key: const PageStorageKey('device-demo-scenarios'),
            title: const Text('Demo scenarios'),
            tilePadding: EdgeInsets.zero,
            children: [
              PreferenceChoices<DemoScenario>(
                title: 'Demo device scenario',
                value: c.demoControls!.scenario,
                enabled: !c.busy,
                options: [
                  for (final value in DemoScenario.values)
                    (
                      value: value,
                      label: value.label,
                      description: value.description,
                    ),
                ],
                onChanged: c.selectScenario,
              ),
              const Text(
                'Scenario controls simulate availability. They do not connect to an ESP32 or measure a battery or sensor.',
              ),
            ],
          ),
      ],
    );
  }
}

class DeviceInformationPage extends StatelessWidget {
  const DeviceInformationPage({super.key, required this.controller});
  final CompanionController controller;
  @override
  Widget build(BuildContext context) => CompanionBody(
    controller: controller,
    children: [
      const SectionTitle('Integration status'),
      const DemoNotice(),
      const AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DeviceStatusLine(
              'Device identity / firmware',
              'Not connected to real hardware',
            ),
            DeviceStatusLine(
              'Phone pipeline',
              'Live guidance integration pending; image testing available',
            ),
            DeviceStatusLine(
              'Standalone pipeline',
              'FOMO + custom CNN experiments pending',
            ),
            DeviceStatusLine(
              'ToF distance sensor',
              'Hardware integration pending; sensor model to confirm',
            ),
            DeviceStatusLine(
              'Settings transport',
              'In-memory mock acknowledgment only',
            ),
          ],
        ),
      ),
      const Text(
        'ToF remains part of the glasses design for measured distance and obstacle warnings. Camera predictions do not replace distance readings. Both future perception pipelines will publish shared PathClearEvents.',
      ),
      const Text(
        'Photo and phone-camera model tests are in Settings. ESP32 camera testing remains in the separate experimental launch.',
      ),
    ],
  );
}

/// The glasses join the phone's hotspot for the camera stream. Android does not
/// expose hotspot settings to apps, so the user types them once here.
class HotspotForm extends StatefulWidget {
  const HotspotForm({
    super.key,
    required this.controller,
    required this.enabled,
  });
  final CompanionController controller;
  final bool enabled;
  @override
  State<HotspotForm> createState() => _HotspotFormState();
}

class _HotspotFormState extends State<HotspotForm> {
  final ssid = TextEditingController(), password = TextEditingController();

  @override
  void dispose() {
    ssid.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (await widget.controller.sendHotspot(ssid.text, password.text)) {
      password.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.enabled && !widget.controller.busy;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Glasses Wi-Fi'),
          const Text(
            'Turn on your phone hotspot on the 2.4 GHz band, then send its name and password to the glasses over Bluetooth. They are saved on the glasses.',
          ),
          TextField(
            controller: ssid,
            enabled: on,
            autocorrect: false,
            maxLength: 32,
            decoration: const InputDecoration(labelText: 'Hotspot name'),
          ),
          TextField(
            controller: password,
            enabled: on,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            maxLength: 64,
            decoration: const InputDecoration(labelText: 'Hotspot password'),
          ),
          FilledButton(
            onPressed: on ? send : null,
            child: const Text('Send to glasses'),
          ),
        ],
      ),
    );
  }
}

/// Live camera view with the ToF distance drawn on top. Shown only while the
/// glasses are reachable over both Bluetooth and Wi-Fi.
class GlassesPreview extends StatefulWidget {
  const GlassesPreview({super.key, required this.ip, required this.distanceMm});
  final String ip;
  final ValueListenable<int?> distanceMm;
  @override
  State<GlassesPreview> createState() => _GlassesPreviewState();
}

class _GlassesPreviewState extends State<GlassesPreview> {
  late Stream<Uint8List> frames = mjpegFrames('http://${widget.ip}:81/stream');

  @override
  void didUpdateWidget(GlassesPreview old) {
    super.didUpdateWidget(old);
    if (old.ip != widget.ip) _restart();
  }

  void _restart() =>
      setState(() => frames = mjpegFrames('http://${widget.ip}:81/stream'));

  static String distanceText(int? mm) =>
      mm == null ? 'Distance: no reading' : 'Distance: $mm mm';

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Live preview'),
        AspectRatio(
          aspectRatio: 4 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: ColoredBox(
              color: Colors.black,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  StreamBuilder<Uint8List>(
                    stream: frames,
                    builder: (context, snap) {
                      if (snap.hasError) {
                        return Center(
                          child: Text(
                            'Video unavailable: ${snap.error}',
                            style: const TextStyle(color: Colors.white),
                            textAlign: TextAlign.center,
                          ),
                        );
                      }
                      if (!snap.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Waiting for video',
                          ),
                        );
                      }
                      return Image.memory(
                        snap.data!,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        semanticLabel: 'Live camera view from the glasses',
                      );
                    },
                  ),
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: ValueListenableBuilder<int?>(
                      valueListenable: widget.distanceMm,
                      builder: (context, mm, _) => DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Text(
                            distanceText(mm),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        TextButton(onPressed: _restart, child: const Text('Restart video')),
      ],
    ),
  );
}
