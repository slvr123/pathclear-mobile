import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import '../model/companion_settings.dart';
import 'components.dart';
import 'companion_components.dart';

class GuidancePreferencesPage extends StatelessWidget {
  const GuidancePreferencesPage({super.key, required this.controller});
  final CompanionController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller, s = c.settings;
    void custom(CompanionSettings value) {
      c.saveSettings(value.copyWith(profile: GuidanceProfile.custom));
    }

    return CompanionBody(
      controller: c,
      children: [
        const SectionTitle('Guidance', subtitle: 'Choose how much you hear.'),
        if (c.isMock)
          const DemoNotice()
        else
          const Text(
            'Live alerts require obstacle alerts. Person and vehicle labels use a recent center mask. The glasses play fixed clips without distance or route instructions.',
          ),
        PreferenceChoices<GuidanceProfile>(
          title: 'Guidance profile',
          value: s.profile,
          enabled: !c.busy,
          options: [
            for (final value in GuidanceProfile.values)
              (
                value: value,
                label: value.label,
                description: switch (value) {
                  GuidanceProfile.minimal => 'Essential alerts only.',
                  GuidanceProfile.balanced =>
                    'Alerts with distance when available.',
                  GuidanceProfile.detailed =>
                    'More context about your surroundings.',
                  GuidanceProfile.custom => 'Your own mix of alerts.',
                },
              ),
          ],
          onChanged: (value) => c.saveSettings(s.withProfile(value)),
        ),
        ExpansionTile(
          key: const PageStorageKey('guidance-alert-categories'),
          title: const Text('Alert categories'),
          tilePadding: EdgeInsets.zero,
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PreferenceSwitch(
                    label: 'Obstacle alerts',
                    description:
                        'Includes stairs when future perception supports them.',
                    value: s.obstacleAlerts,
                    onChanged: c.busy
                        ? null
                        : (value) => custom(s.copyWith(obstacleAlerts: value)),
                  ),
                  PreferenceSwitch(
                    label: 'Vehicle alerts',
                    value: s.vehicleAlerts,
                    onChanged: c.busy
                        ? null
                        : (value) => custom(s.copyWith(vehicleAlerts: value)),
                  ),
                  PreferenceSwitch(
                    label: 'Person alerts',
                    value: s.personAlerts,
                    onChanged: c.busy
                        ? null
                        : (value) => custom(s.copyWith(personAlerts: value)),
                  ),
                  PreferenceSwitch(
                    label: 'Crosswalk guidance',
                    description:
                        'Demo examples only. Does not indicate that crossing is safe.',
                    value: s.crosswalkGuidance,
                    onChanged: c.busy
                        ? null
                        : (value) =>
                              custom(s.copyWith(crosswalkGuidance: value)),
                  ),
                  PreferenceSwitch(
                    label: 'Path guidance',
                    description:
                        'Demo examples only. Route planning is not available.',
                    value: s.pathGuidance,
                    onChanged: c.busy
                        ? null
                        : (value) => custom(s.copyWith(pathGuidance: value)),
                  ),
                  PreferenceSwitch(
                    label: 'Distance announcements',
                    value: s.distanceAnnouncements,
                    onChanged: c.busy
                        ? null
                        : (value) =>
                              custom(s.copyWith(distanceAnnouncements: value)),
                  ),
                ],
              ),
            ),
          ],
        ),
        ExpansionTile(
          key: const PageStorageKey('guidance-timing-detail'),
          title: const Text('Timing & detail'),
          tilePadding: EdgeInsets.zero,
          children: [
            PreferenceChoices<GuidanceDetail>(
              title: 'Message detail',
              value: s.detail,
              enabled: !c.busy,
              options: [
                for (final value in GuidanceDetail.values)
                  (value: value, label: value.label, description: null),
              ],
              onChanged: (value) => custom(s.copyWith(detail: value)),
            ),
            PreferenceChoices<AlertFrequency>(
              title: 'Alert frequency',
              value: s.frequency,
              enabled: !c.busy,
              options: [
                for (final value in AlertFrequency.values)
                  (value: value, label: value.label, description: null),
              ],
              onChanged: (value) => custom(s.copyWith(frequency: value)),
            ),
            PreferenceChoices<WarningDistance>(
              title: 'Warning preference',
              value: s.warningDistance,
              enabled: !c.busy,
              options: [
                for (final value in WarningDistance.values)
                  (value: value, label: value.label, description: null),
              ],
              onChanged: (value) => custom(s.copyWith(warningDistance: value)),
            ),
            const Text(
              'Send your warning distance from Device to apply it on the glasses. Use a stationary target to check the result.',
            ),
          ],
        ),
      ],
    );
  }
}
