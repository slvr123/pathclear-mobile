import 'package:flutter/material.dart';
import '../controllers/app_controller.dart';
import '../controllers/device_controller.dart';
import '../model/segmentation.dart';
import 'components.dart';
import 'camera_page.dart';

class DiagnosticsPage extends StatelessWidget {
  const DiagnosticsPage({
    super.key,
    required this.controller,
    required this.device,
    this.toolsInitially = false,
    this.historyInitially = false,
  });
  final AppController controller;
  final DeviceController device;
  final bool toolsInitially, historyInitially;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, device]),
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Diagnostics')),
      body: SafeArea(
        child: toolsInitially
            ? CameraPage(controller: controller)
            : PageBody(
                children: [
                  const SectionTitle(
                    'Check the prototype',
                    subtitle: 'The eyewear session is paused while testing.',
                  ),
                  if (controller.error != null) Text(controller.error!),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Model integration',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Epoch 16 · seven active scene categories. The reference check verifies integration, not accuracy on new scenes.',
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: controller.busy
                              ? null
                              : controller.verifyModel,
                          child: Text(
                            controller.busy
                                ? 'Checking model...'
                                : 'Run model check',
                          ),
                        ),
                        if (controller.analysis?.agreement != null)
                          Text(
                            'Reference agreement: ${(controller.analysis!.agreement! * 100).toStringAsFixed(3)}%',
                          ),
                        const SizedBox(height: 12),
                        Text(classNames.take(7).join(' · ')),
                        const SizedBox(height: 12),
                        const Text(
                          'Stairs, Crosswalk and Uneven Pavement are inactive. Face recognition, distance sensors and route navigation are not available.',
                        ),
                      ],
                    ),
                  ),
                  AppCard(
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Phone audio for testing'),
                          subtitle: const Text(
                            'Explicitly use the phone speaker instead of eyewear. Resets when the app process restarts. Changing output requires a new audio check.',
                          ),
                          value: device.phoneTestOutput,
                          onChanged: device.testing
                              ? null
                              : device.setPhoneTestOutput,
                        ),
                        if (device.error != null) Text(device.error!),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: controller.busy
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DiagnosticsPage(
                                controller: controller,
                                device: device,
                                toolsInitially: true,
                              ),
                            ),
                          ),
                    icon: const Icon(Icons.science_outlined),
                    label: const Text('Photo & camera testing'),
                  ),
                  ExpansionTile(
                    initiallyExpanded: historyInitially,
                    title: const Text('Recent results'),
                    subtitle: Text(
                      '${controller.activity.length} saved summaries',
                    ),
                    children: [
                      if (controller.activity.isEmpty)
                        const ListTile(title: Text('No analyses yet')),
                      for (final entry in controller.activity)
                        ListTile(
                          title: Text(entry.source),
                          subtitle: Text(
                            '${entry.time.toLocal().toString().substring(0, 19)}\n${entry.labels.join(', ')} · ${entry.inferenceMs} ms inference',
                          ),
                        ),
                    ],
                  ),
                  const Text(
                    'Images are not stored in history. At most 100 result summaries are kept on this phone.',
                  ),
                ],
              ),
      ),
    ),
  );
}
