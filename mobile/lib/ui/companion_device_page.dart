import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import '../services/companion_device.dart';
import 'developer_view.dart';
import 'glasses_network_card.dart';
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
    Future<void> openDeveloper({required bool offline}) async {
      if (offline || c.live == null) await c.stopGuidance();
      if (!context.mounted) return;
      openCompanionPage(
        context,
        c,
        'Developer view',
        () => DeveloperView(controller: c, offline: offline),
      );
    }

    Future<void> connectPathClear() async {
      await c.reconnect();
      if (!context.mounted ||
          c.error != null ||
          c.deviceRepository.isMock ||
          wifi?.needsGlassesWifi != true ||
          wifi?.glassesIp != null) {
        return;
      }
      await GlassesNetworkCard.connectDefault();
    }

    return CompanionBody(
      controller: c,
      children: [
        const SectionTitle('Device'),
        if (c.deviceRepository.isMock) const DemoNotice(),
        AppCard(
          child: Column(
            children: [
              CompanionRow(
                title: 'Developer view',
                icon: Icons.videocam_outlined,
                value: wifi != null && d.connected
                    ? 'Live camera, segmentation and distance'
                    : 'Connect glasses over Bluetooth for live video',
                onTap: c.busy || wifi == null || !d.connected
                    ? null
                    : () => openDeveloper(offline: false),
              ),
              const Divider(height: 1),
              CompanionRow(
                title: 'Offline testing',
                icon: Icons.photo_library_outlined,
                value: 'Try Developer view with a sample image',
                onTap: c.busy ? null : () => openDeveloper(offline: true),
              ),
            ],
          ),
        ),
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
                      : 'Glasses report ${wifi.glassesIp}',
                ),
              DeviceStatusLine(
                'Battery',
                d.batteryLevel == null ? 'Unknown' : '${d.batteryLevel}%$demo',
              ),
              DeviceStatusLine(
                'Operating mode',
                d.currentMode?.label ?? 'Unknown',
              ),
              if (c.live != null)
                DeviceStatusLine(
                  'Firmware',
                  c.live!.link.firmware ?? 'Unknown',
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
        if (c.live != null) const GlassesNetworkCard(),
        FilledButton(
          onPressed: c.busy ? null : connectPathClear,
          child: Text(
            c.deviceRepository.isMock
                ? 'Reconnect $label'
                : 'Connect PathClear',
          ),
        ),
        if (!c.deviceRepository.isMock)
          const Text(
            'Turns on Bluetooth if needed, connects to the glasses, and asks Android to join PathClear Wi-Fi when required.',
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
        if (wifi != null)
          ExpansionTile(
            title: const Text('Advanced hotspot setup'),
            children: [HotspotForm(controller: c, enabled: d.connected)],
          ),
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
      if (controller.deviceRepository.isMock) const DemoNotice(),
      const AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DeviceStatusLine(
              'Developer view',
              'Fast-SCNN segmentation on the phone',
            ),
            DeviceStatusLine('Wi-Fi', 'Glasses camera stream'),
            DeviceStatusLine(
              'Bluetooth',
              'VL53L1X distance and warning threshold',
            ),
            DeviceStatusLine(
              'Standalone mode',
              'Distance alerts on the glasses',
            ),
          ],
        ),
      ),
      const Text(
        'Live tests use the glasses speaker for proximity warnings. Photo and phone-camera tests are in Settings.',
      ),
    ],
  );
}

/// Optional provisioning for firmware configured to join a phone hotspot.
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
            'For the default setup, join PathClear-Glasses in Android Wi-Fi settings. Stay connected even if Android reports no internet. Then open Developer view.',
          ),
          const SizedBox(height: 16),
          const Text(
            'Only use this form if your glasses are configured to join a phone hotspot. Turn on your 2.4 GHz hotspot and send its details over Bluetooth.',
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
