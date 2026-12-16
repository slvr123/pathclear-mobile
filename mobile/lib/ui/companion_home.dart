import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import 'components.dart';
import 'live_controls.dart';
import 'companion_components.dart';
import 'glasses_illustration.dart';
import 'processing_mode_page.dart';

class CompanionHome extends StatelessWidget {
  const CompanionHome({
    super.key,
    required this.controller,
    required this.openGuidance,
    required this.openDevice,
  });
  final CompanionController controller;
  final VoidCallback openGuidance, openDevice;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    final scheme = Theme.of(context).colorScheme;
    return CompanionBody(
      controller: c,
      children: [
        _DeviceHero(controller: c),
        if (c.live != null)
          LiveControls(controller: c)
        else ...[
          FilledButton(
            onPressed: c.busy
                ? null
                : c.guidanceRunning
                ? c.stopGuidance
                : c.ready
                ? c.startGuidance
                : null,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    c.guidanceRunning
                        ? 'Pause demo guidance'
                        : 'Start demo guidance',
                  ),
                ),
                const SizedBox(width: 12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.onPrimary.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: Icon(
                      c.guidanceRunning
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            container: true,
            child: Center(
              child: Text(
                c.readiness,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
            ),
          ),
        ],
        AppCard(
          child: Column(
            children: [
              CompanionRow(
                title: 'Choose processing mode',
                value:
                    '${c.settings.mode.label} · ${c.effectiveMode?.label ?? 'Unavailable'}',
                icon: Icons.tune_rounded,
                onTap: c.busy
                    ? null
                    : () => openCompanionPage(
                        context,
                        c,
                        'Processing mode',
                        () => ProcessingModePage(controller: c),
                      ),
              ),
              const Divider(height: 1, indent: 56),
              CompanionRow(
                title: 'Customize guidance',
                value: c.settings.profile.label,
                icon: Icons.graphic_eq_rounded,
                onTap: openGuidance,
              ),
              const Divider(height: 1, indent: 56),
              CompanionRow(
                title: 'Open device status',
                value: 'Camera, ToF & connection',
                icon: Icons.sensors_rounded,
                onTap: openDevice,
              ),
            ],
          ),
        ),
        if (c.live == null && c.lastGuidance != null)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Latest demo message',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(c.lastGuidance!),
                TextButton.icon(
                  onPressed: c.repeatGuidance,
                  icon: const Icon(Icons.volume_up_outlined),
                  label: const Text('Repeat demo message'),
                ),
              ],
            ),
          ),
        if (c.isMock) const Center(child: DemoNotice()),
      ],
    );
  }
}

class _DeviceHero extends StatelessWidget {
  const _DeviceHero({required this.controller});
  final CompanionController controller;
  @override
  Widget build(BuildContext context) {
    final device = controller.device;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 6 * (1 - value)),
          child: child,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? const [
                    Color(0xff29343e),
                    Color(0xff232a32),
                    Color(0xff272e38),
                  ]
                : const [
                    Color(0xffe5edf0),
                    Color(0xffedf1ef),
                    Color(0xffe9ecf3),
                  ],
          ),
          border: Border.all(
            color: dark ? const Color(0xff3b4651) : const Color(0xffdce5e8),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MY DEVICE',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.8,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const GlassesIllustration(),
            const Text(
              'PathClear glasses',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w700,
                letterSpacing: -.8,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                DeviceBadge(
                  label: device.connected
                      ? controller.deviceRepository.isMock
                            ? 'Connected · Demo'
                            : 'Connected'
                      : 'Disconnected',
                  icon: device.connected
                      ? Icons.bluetooth_connected
                      : Icons.bluetooth_disabled,
                  semanticLabel:
                      'Glasses, ${device.connected ? (controller.deviceRepository.isMock ? 'Connected (demo)' : 'Connected') : 'Disconnected'}',
                ),
                DeviceBadge(
                  label: device.batteryLevel == null
                      ? 'Battery unknown'
                      : '${device.batteryLevel}%',
                  icon: Icons.battery_5_bar_rounded,
                  semanticLabel: device.batteryLevel == null
                      ? 'Glasses battery unknown'
                      : 'Glasses battery, ${device.batteryLevel} percent, demo',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
