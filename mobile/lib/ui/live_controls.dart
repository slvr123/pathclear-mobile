import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import 'companion_components.dart';
import 'components.dart';

class LiveControls extends StatelessWidget {
  const LiveControls({
    super.key,
    required this.controller,
    this.inPreview = false,
  });
  final CompanionController controller;
  final bool inPreview;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final live = c.live!;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(
            'Live alerts',
            subtitle: 'Stationary testing only. Keep this app open.',
          ),
          PreferenceSwitch(
            label: 'Enable glasses voice clips',
            description:
                'Standalone distance alerts stay under glasses control.',
            value: c.settings.voiceEnabled,
            onChanged: c.busy
                ? null
                : (on) => c.saveSettings(c.settings.copyWith(voiceEnabled: on)),
          ),
          FilledButton.icon(
            onPressed: c.busy
                ? null
                : c.guidanceRunning
                ? c.stopGuidance
                : c.ready && (!inPreview || !live.video.paused)
                ? c.startGuidance
                : null,
            icon: Icon(
              c.guidanceRunning ? Icons.stop_rounded : Icons.play_arrow_rounded,
            ),
            label: Text(
              c.guidanceRunning ? 'Stop live alerts' : 'Start live alerts',
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              inPreview && !c.guidanceRunning && live.video.paused && c.ready
                  ? 'Restart the camera to continue.'
                  : c.readiness,
            ),
          ),
          DeviceStatusLine(
            'Glasses mode',
            c.device.currentMode?.label ?? 'Unknown',
          ),
          if (c.guidanceRunning) ...[
            DeviceStatusLine('Decision', live.fusion.reason),
            if (live.lastClip != null)
              DeviceStatusLine('Last command', live.lastClip!),
          ],
        ],
      ),
    );
  }
}
