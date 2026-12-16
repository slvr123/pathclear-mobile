import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import 'components.dart';
import 'companion_components.dart';
import 'image_model_test_page.dart';
import 'phone_camera_test_page.dart';

class CompanionSettingsPage extends StatelessWidget {
  const CompanionSettingsPage({
    super.key,
    required this.controller,
    required this.openGuidance,
  });
  final CompanionController controller;
  final VoidCallback openGuidance;
  Future<void> openTest(BuildContext context, Widget page) async {
    await controller.stopGuidance();
    if (!context.mounted) return;
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final c = controller, s = c.settings;
    return CompanionBody(
      controller: c,
      children: [
        const SectionTitle('Settings'),
        AppCard(
          child: Column(
            children: [
              CompanionRow(
                title: 'Speech',
                icon: Icons.volume_up_outlined,
                value: s.voiceEnabled
                    ? c.live != null
                          ? 'On · Glasses clips'
                          : 'On · ${s.phoneSpeaker ? 'Phone speaker' : 'Glasses audio'}'
                    : 'Off',
                onTap: () => openCompanionPage(
                  context,
                  c,
                  'Speech',
                  () => CompanionSpeechPage(controller: c),
                ),
              ),
              const Divider(height: 1),
              PreferenceSwitch(
                label: 'Dark appearance',
                value: s.darkMode,
                onChanged: c.busy
                    ? null
                    : (value) => c.saveSettings(s.copyWith(darkMode: value)),
              ),
            ],
          ),
        ),
        const Text(
          'TEST THE MODEL',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        AppCard(
          child: Column(
            children: [
              CompanionRow(
                title: 'Test model with an image',
                value: 'Choose a photo',
                icon: Icons.photo_outlined,
                onTap: c.busy
                    ? null
                    : () => openTest(context, const ImageModelTestPage()),
              ),
              const Divider(height: 1),
              CompanionRow(
                title: 'Test with phone camera',
                value: 'Single frame or repeated analysis',
                icon: Icons.camera_alt_outlined,
                onTap: c.busy
                    ? null
                    : () => openTest(context, const PhoneCameraTestPage()),
              ),
            ],
          ),
        ),
        const Text(
          'Photo and phone-camera tests run locally on Android. No glasses needed.',
          style: TextStyle(fontSize: 14),
        ),
        const ExpansionTile(
          title: Text('About this prototype'),
          tilePadding: EdgeInsets.zero,
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'Open Developer view on the Device tab for glasses video, distance and segmentation. Live alerts require a connected pair and an explicit start. Offline tests never send alerts.',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class CompanionSpeechPage extends StatelessWidget {
  const CompanionSpeechPage({super.key, required this.controller});
  final CompanionController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller, s = c.settings;
    return CompanionBody(
      controller: c,
      children: [
        AppCard(
          child: Column(
            children: [
              PreferenceSwitch(
                label: c.live != null
                    ? 'Enable glasses voice clips'
                    : 'Speak demo guidance',
                value: s.voiceEnabled,
                onChanged: c.busy
                    ? null
                    : (v) => c.saveSettings(s.copyWith(voiceEnabled: v)),
              ),
              PreferenceSwitch(
                label: c.live != null
                    ? 'Use phone speaker for speech tests'
                    : 'Use phone speaker for demo speech',
                description: c.live != null
                    ? 'Live alerts use recorded clips on the glasses. Speech speed and TalkBack preferences apply to phone speech.'
                    : 'Off uses connected glasses audio.',
                value: s.phoneSpeaker,
                onChanged: c.busy
                    ? null
                    : (v) => c.saveSettings(s.copyWith(phoneSpeaker: v)),
              ),
              PreferenceSwitch(
                label: 'Avoid speech overlap with TalkBack',
                value: s.quietWithTalkBack,
                onChanged: c.busy
                    ? null
                    : (v) => c.saveSettings(s.copyWith(quietWithTalkBack: v)),
              ),
            ],
          ),
        ),
        PreferenceChoices<double>(
          title: 'Speech speed',
          value: s.speechRate,
          enabled: !c.busy,
          options: [
            if (![.3, .45, .65].contains(s.speechRate))
              (
                value: s.speechRate,
                label: 'Saved speech speed',
                description: null,
              ),
            (value: .3, label: 'Slower', description: null),
            (value: .45, label: 'Standard speed', description: null),
            (value: .65, label: 'Faster', description: null),
          ],
          onChanged: (v) => c.saveSettings(s.copyWith(speechRate: v)),
        ),
        OutlinedButton(
          onPressed: c.busy ? null : c.testSpeech,
          child: const Text('Test speech output'),
        ),
        const Text(
          'Requires an Android offline English voice. Check media volume before testing.',
        ),
      ],
    );
  }
}
