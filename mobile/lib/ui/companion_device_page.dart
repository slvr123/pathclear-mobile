import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import '../services/companion_device.dart';
import 'components.dart';
import 'companion_components.dart';

class CompanionDevicePage extends StatelessWidget {
  const CompanionDevicePage({super.key, required this.controller});
  final CompanionController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller, d = c.device;
    String status(bool ready) => !d.connected
        ? 'Unknown'
        : ready
        ? 'Ready (demo)'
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
                d.connected ? 'Connected (demo)' : 'Disconnected',
              ),
              DeviceStatusLine(
                'Battery',
                d.batteryLevel == null
                    ? 'Unknown'
                    : '${d.batteryLevel}% (demo)',
              ),
              DeviceStatusLine('Camera', status(d.cameraReady)),
              DeviceStatusLine('ToF distance sensor', status(d.tofReady)),
              DeviceStatusLine(
                'Last demo synchronization',
                d.lastSync == null
                    ? 'Not synchronized'
                    : '${MaterialLocalizations.of(context).formatShortDate(d.lastSync!)} ${TimeOfDay.fromDateTime(d.lastSync!).format(context)}',
              ),
              Text(
                c.settingsPending
                    ? 'Settings ready to sync.'
                    : 'Settings synced (demo).',
              ),
            ],
          ),
        ),
        FilledButton(
          onPressed: c.busy ? null : c.reconnect,
          child: const Text('Reconnect demo glasses'),
        ),
        OutlinedButton(
          onPressed: c.busy || !d.connected ? null : c.testDevice,
          child: const Text('Test demo glasses'),
        ),
        OutlinedButton(
          onPressed: c.busy || !d.connected ? null : c.synchronize,
          child: Text(
            c.syncing
                ? 'Synchronizing demo settings...'
                : 'Synchronize demo settings',
          ),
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
