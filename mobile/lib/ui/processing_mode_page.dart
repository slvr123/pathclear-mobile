import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import '../model/device_state.dart';
import 'components.dart';
import 'companion_components.dart';

class ProcessingModePage extends StatelessWidget {
  const ProcessingModePage({super.key, required this.controller});
  final CompanionController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    return CompanionBody(
      controller: c,
      children: [
        const SectionTitle(
          'Processing mode',
          subtitle:
              'Phone processing is recommended when connected. You can choose either mode.',
        ),
        if (c.isMock) const DemoNotice(),
        PreferenceChoices<ProcessingMode>(
          title: 'Mode preference',
          value: c.settings.mode,
          enabled: !c.busy,
          options: [
            for (final mode in ProcessingMode.values)
              (value: mode, label: mode.label, description: mode.description),
          ],
          onChanged: (value) =>
              c.saveSettings(c.settings.copyWith(mode: value)),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DeviceStatusLine(
                'Current processing',
                c.device.currentMode?.label ?? 'Unavailable',
              ),
              Text(
                c.live != null
                    ? 'Automatic and Full request phone processing during a live test. The glasses revert to standalone if the link fails. Changing mode stops the test.'
                    : c.effectiveMode == null
                    ? 'The selected mode cannot run with the current demo device state.'
                    : 'Changing modes pauses a running demo. Start again from Home.',
              ),
            ],
          ),
        ),
        const Text(
          'Standalone mode uses distance warnings on the glasses. A disconnected phone cannot confirm their live status.',
        ),
      ],
    );
  }
}
