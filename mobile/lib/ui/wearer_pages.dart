import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import '../model/companion_settings.dart';
import '../model/device_state.dart';
import 'accessible_setup.dart';
import 'companion_components.dart';
import 'companion_device_page.dart' show HotspotForm;
import 'components.dart';
import 'glasses_illustration.dart';
import 'glasses_network_card.dart';
import 'research_tools.dart';

class WearerWelcome extends StatelessWidget {
  const WearerWelcome(this.c, {super.key});
  final CompanionController c;
  @override
  Widget build(BuildContext context) {
    final s = c.settings, t = s.tr;
    final intro = t(
      'PathClear connects to your glasses for stationary tests. Stay still and keep this app open. Allow Nearby devices so the phone can find your glasses.',
      'Ikinokonekta ng PathClear ang iyong salamin para sa pagsubok habang nakatigil. Huwag maglakad. Panatilihing bukas ang app. Payagan ang Nearby devices para mahanap ang salamin.',
    );
    Future<void> begin(bool setup) async {
      await c.silence();
      if (await c.saveSettings(s.copyWith(onboarded: true)) &&
          context.mounted &&
          setup) {
        showSetup(context, c);
      }
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: CompanionBody(
              controller: c,
              children: [
                const SizedBox(height: 16),
                SectionTitle(
                  t(
                    'Welcome to PathClear',
                    'Maligayang pagdating sa PathClear',
                  ),
                ),
                OutlinedButton(
                  onPressed: c.busy
                      ? null
                      : () => c.saveSettings(s.copyWith(filipino: !s.filipino)),
                  child: Text(t('Gamitin ang Filipino', 'Use English')),
                ),
                Text(intro),
                ReadButton(
                  c,
                  Reading.introduction,
                  intro,
                  label: t('Read introduction', 'Basahin ang panimula'),
                ),
                FilledButton(
                  onPressed: c.busy ? null : () => begin(true),
                  child: Text(t('Set up my glasses', 'Ihanda ang salamin')),
                ),
                OutlinedButton(
                  onPressed: c.busy ? null : () => begin(false),
                  child: Text(t('Go to Home', 'Pumunta sa Simula')),
                ),
                Text(
                  t(
                    'Test history stays on this phone. Turn it off or delete it in Settings.',
                    'Nasa teleponong ito ang tala ng pagsubok. Maaaring i-off o burahin sa Mga Setting.',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class WearerHome extends StatelessWidget {
  const WearerHome(this.c, this.selectTab, {super.key});
  final CompanionController c;
  final ValueChanged<int> selectTab;
  @override
  Widget build(BuildContext context) {
    final d = c.device, s = c.settings, t = s.tr;
    final running = c.guidanceRunning;
    final scheme = Theme.of(context).colorScheme;
    final connected = d.connected;
    final standalone = s.mode == ProcessingMode.standalone;
    final guidanceIssue = standalone || !s.obstacleAlerts;
    final help = connected && guidanceIssue;
    final canEnable =
        connected &&
        !guidanceIssue &&
        !s.voiceEnabled &&
        d.cameraReady &&
        d.tofReady &&
        c.wifiSetup?.glassesIp != null;
    final status = connected
        ? t('Glasses connected', 'Nakakonekta ang salamin')
        : t('Glasses disconnected', 'Hindi nakakonekta ang salamin');
    return CompanionBody(
      controller: c,
      children: [
        AnimatedContainer(
          duration:
              MediaQuery.disableAnimationsOf(context) ||
                  MediaQuery.accessibleNavigationOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: connected
                ? scheme.primaryContainer
                : scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    connected
                        ? Icons.bluetooth_connected
                        : Icons.bluetooth_disabled,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        status,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ),
                  if (!s.largeControls &&
                      MediaQuery.textScalerOf(context).scale(16) < 22 &&
                      MediaQuery.sizeOf(context).width >= 360)
                    const SizedBox(
                      width: 72,
                      height: 44,
                      child: FittedBox(
                        child: SizedBox(
                          width: 280,
                          child: GlassesIllustration(),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Semantics(liveRegion: running, child: Text(c.localizedReadiness)),
              const SizedBox(height: 16),
              if (running)
                FilledButton.icon(
                  onPressed: c.stopGuidance,
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: Text(t('Stop live alerts', 'Itigil ang mga babala')),
                )
              else if (c.ready)
                FilledButton.icon(
                  onPressed: c.busy ? null : c.startGuidance,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(t('Start live alerts', 'Simulan ang mga babala')),
                )
              else
                FilledButton(
                  onPressed: c.busy
                      ? null
                      : () => help
                            ? selectTab(1)
                            : canEnable
                            ? c.saveSettings(s.copyWith(voiceEnabled: true))
                            : showSetup(
                                context,
                                c,
                                step: !connected
                                    ? 0
                                    : !d.tofReady || !d.cameraReady
                                    ? 2
                                    : 1,
                              ),
                  child: Text(
                    help
                        ? t('Open guidance', 'Buksan ang Gabay')
                        : canEnable
                        ? t(
                            'Enable glasses voice clips',
                            'I-on ang boses ng salamin',
                          )
                        : t('Set up glasses', 'Ihanda ang salamin'),
                  ),
                ),
              const SizedBox(height: 8),
              ReadButton(
                c,
                Reading.status,
                c.statusSummary,
                label: t('Read status aloud', 'Basahin ang katayuan'),
              ),
            ],
          ),
        ),
        Text(
          t(
            'Stationary tests only. Keep PathClear open. The glasses control their own distance alerts.',
            'Para lang sa pagsubok habang nakatigil. Panatilihing bukas ang PathClear. Kontrolado ng salamin ang sarili nitong babala sa distansya.',
          ),
        ),
        if (!s.largeControls)
          AppCard(
            child: Column(
              children: [
                CompanionRow(
                  title: t('Device health', 'Kalagayan ng kagamitan'),
                  icon: Icons.monitor_heart_outlined,
                  onTap: () => selectTab(2),
                ),
                const Divider(height: 1),
                CompanionRow(
                  title: t('Alert preferences', 'Mga babala'),
                  icon: Icons.tune,
                  onTap: () => selectTab(1),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class WearerGuidance extends StatelessWidget {
  const WearerGuidance(this.c, {super.key});
  final CompanionController c;
  @override
  Widget build(BuildContext context) {
    final s = c.settings, t = s.tr;
    final editable = !c.busy && !c.guidanceRunning;
    void save(CompanionSettings next) =>
        c.saveSettings(next.copyWith(profile: GuidanceProfile.custom));
    return CompanionBody(
      controller: c,
      children: [
        SectionTitle(
          t('Guidance', 'Gabay'),
          subtitle: c.guidanceRunning
              ? t(
                  'Stop the test to edit alerts.',
                  'Itigil ang pagsubok para baguhin ang mga babala.',
                )
              : t(
                  'Live alerts use recorded clips on the glasses.',
                  'Gumagamit ang salamin ng mga nakarekord na babala.',
                ),
        ),
        AppCard(
          child: Column(
            children: [
              PreferenceSwitch(
                label: t(
                  'Enable glasses voice clips',
                  'I-on ang boses ng salamin',
                ),
                description: t(
                  'Required for phone alerts. Standalone alerts are separate.',
                  'Kailangan sa mga babala ng telepono. Hiwalay ang mga babala ng salamin.',
                ),
                value: s.voiceEnabled,
                onChanged: editable
                    ? (v) => save(s.copyWith(voiceEnabled: v))
                    : null,
              ),
              PreferenceSwitch(
                label: t('Obstacle alerts', 'Babala sa hadlang'),
                description: t(
                  'Required for live tests.',
                  'Kailangan sa aktuwal na pagsubok.',
                ),
                value: s.obstacleAlerts,
                onChanged: editable
                    ? (v) => save(s.copyWith(obstacleAlerts: v))
                    : null,
              ),
              PreferenceSwitch(
                label: t('Vehicle alerts', 'Babala sa sasakyan'),
                value: s.vehicleAlerts,
                onChanged: editable
                    ? (v) => save(s.copyWith(vehicleAlerts: v))
                    : null,
              ),
              PreferenceSwitch(
                label: t('Person alerts', 'Babala sa tao'),
                value: s.personAlerts,
                onChanged: editable
                    ? (v) => save(s.copyWith(personAlerts: v))
                    : null,
              ),
            ],
          ),
        ),
        PreferenceChoices<ProcessingMode>(
          title: t('Processing mode', 'Mode ng pagproseso'),
          value: s.mode,
          enabled: editable,
          options: [
            (
              value: ProcessingMode.automatic,
              label: t('Automatic', 'Awtomatiko'),
              description: t(
                'Use the phone during a live test. The glasses can fall back to distance alerts.',
                'Gamitin ang telepono sa pagsubok. Maaaring bumalik ang salamin sa babala sa distansya.',
              ),
            ),
            if (s.mode == ProcessingMode.full)
              (
                value: ProcessingMode.full,
                label: t('Phone processing', 'Telepono'),
                description: t(
                  'Saved preference. Works like Automatic in this build.',
                  'Gaya ng Awtomatiko sa bersyong ito.',
                ),
              ),
            (
              value: ProcessingMode.standalone,
              label: t('Glasses only', 'Salamin lang'),
              description: t(
                'Distance alerts without phone processing.',
                'Mga babala sa distansya nang walang telepono.',
              ),
            ),
          ],
          onChanged: (v) => save(s.copyWith(mode: v)),
        ),
        PreferenceChoices<WarningDistance>(
          title: t('Warning distance', 'Distansya ng babala'),
          value: s.warningDistance,
          enabled: editable,
          options: [
            for (final distance in WarningDistance.values.reversed)
              (
                value: distance,
                label: t(
                  '${distance.meters.toInt()} ${distance.meters == 1 ? 'meter' : 'meters'}',
                  '${distance.meters.toInt()} metro',
                ),
                description: null,
              ),
          ],
          onChanged: (v) => save(s.copyWith(warningDistance: v)),
        ),
        Text(
          c.wifiSetup?.thresholdMm == null
              ? t(
                  'Current glasses setting unknown.',
                  'Hindi alam ang kasalukuyang setting.',
                )
              : t(
                  'Glasses currently report ${c.wifiSetup!.thresholdMm! / 1000} m.',
                  'Kasalukuyang sukat sa salamin, ${c.wifiSetup!.thresholdMm! / 1000} m.',
                ),
        ),
        OutlinedButton(
          onPressed: editable && c.device.connected ? c.synchronize : null,
          child: Text(
            t('Send distance to glasses', 'Ipadala ang distansya sa salamin'),
          ),
        ),
        PreferenceChoices<AlertFrequency>(
          title: t(
            'Minimum time between clips',
            'Pinakamaikling pagitan ng mga babala',
          ),
          value: s.frequency,
          enabled: editable,
          options: [
            for (final f in AlertFrequency.values.reversed)
              (
                value: f,
                label: t('${f.gapSeconds} seconds', '${f.gapSeconds} segundo'),
                description: null,
              ),
          ],
          onChanged: (v) => save(s.copyWith(frequency: v)),
        ),
      ],
    );
  }
}

class WearerDevice extends StatelessWidget {
  const WearerDevice(this.c, {super.key});
  final CompanionController c;
  @override
  Widget build(BuildContext context) {
    final t = c.settings.tr;
    final idle = !c.busy && !c.guidanceRunning;
    return CompanionBody(
      controller: c,
      children: [
        SectionTitle(t('Device health', 'Kalagayan ng kagamitan')),
        ReadButton(
          c,
          Reading.device,
          c.deviceSummary,
          label: t('Read device status', 'Basahin ang katayuan'),
        ),
        HardwareStatus(c),
        if (!c.guidanceRunning) ...[
          FilledButton(
            onPressed: idle ? () => showSetup(context, c) : null,
            child: Text(t('Guided setup', 'Gabay sa pag-setup')),
          ),
          if (!c.device.connected) ConnectionActions(c),
          GlassesNetworkCard(filipino: c.settings.filipino),
          AndroidAction('wifi', t('Open Wi-Fi settings', 'Buksan ang Wi-Fi')),
          if (c.device.connected) ...[
            OutlinedButton(
              onPressed: idle ? c.testDevice : null,
              child: Text(t('Test glasses', 'Suriin ang salamin')),
            ),
            OutlinedButton(
              onPressed: idle ? c.reconnect : null,
              child: Text(t('Reconnect glasses', 'Ikonekta muli ang salamin')),
            ),
          ],
        ],
        AppCard(
          child: Column(
            children: [
              CompanionRow(
                title: t('Companion view', 'Para sa kasama'),
                value: t(
                  'Read-only checks on this phone',
                  'Suriin sa teleponong ito',
                ),
                icon: Icons.people_outline,
                onTap: () => openCompanionPage(
                  context,
                  c,
                  t('Companion view', 'Para sa kasama'),
                  () => CompanionOverview(c),
                ),
              ),
              const Divider(height: 1),
              CompanionRow(
                title: t('Distance check', 'Suriin ang distansya'),
                icon: Icons.straighten,
                value: c.guidanceRunning
                    ? t('Stop alerts to check', 'Itigil muna ang mga babala')
                    : null,
                onTap: idle
                    ? () => openCompanionPage(
                        context,
                        c,
                        t('Distance check', 'Suriin ang distansya'),
                        () => DistanceCheck(c),
                      )
                    : null,
              ),
              const Divider(height: 1),
              CompanionRow(
                title: 'Developer tools',
                value: 'Developer view, offline testing and diagnostics',
                icon: Icons.code,
                onTap: () => showTools(context, c),
              ),
            ],
          ),
        ),
        if (idle && c.device.connected)
          ExpansionTile(
            title: Text(t('Advanced hotspot setup', 'Hotspot setup')),
            children: [HotspotForm(controller: c, enabled: true)],
          ),
      ],
    );
  }
}

class CompanionOverview extends StatelessWidget {
  const CompanionOverview(this.c, {super.key});
  final CompanionController c;
  @override
  Widget build(BuildContext context) {
    final t = c.settings.tr;
    return PageBody(
      children: [
        Text(
          t(
            'Review these checks together. No remote access or location sharing.',
            'Suriin ito kasama ng gumagamit. Walang pagbabahagi ng lokasyon o malayuang pag-access.',
          ),
        ),
        Semantics(liveRegion: true, child: Text(c.localizedReadiness)),
        HardwareStatus(c),
        Text(
          t(
            'Ask the wearer to confirm the speaker and the selected warning distance. A command does not confirm that sound was heard.',
            'Itanong kung narinig ang speaker at tama ang layo ng babala. Hindi garantiya ng tunog ang ipinadalang utos.',
          ),
        ),
        if (c.guidanceRunning && c.live?.lastClip != null)
          DeviceStatusLine(t('Last command', 'Huling utos'), c.live!.lastClip!),
      ],
    );
  }
}

class WearerSettings extends StatelessWidget {
  const WearerSettings(this.c, {super.key});
  final CompanionController c;
  @override
  Widget build(BuildContext context) {
    final s = c.settings, t = s.tr;
    return CompanionBody(
      controller: c,
      children: [
        SectionTitle(t('Settings', 'Mga Setting')),
        PreferenceChoices<bool>(
          title: 'Language / Wika',
          value: s.filipino,
          enabled: !c.busy,
          options: const [
            (value: false, label: 'English', description: null),
            (value: true, label: 'Filipino', description: null),
          ],
          onChanged: (v) => c.saveSettings(s.copyWith(filipino: v)),
        ),
        Text(
          t(
            'Applies to everyday controls and phone prompts. Glasses recordings and developer tools use English.',
            'Para sa mga kontrol at boses ng telepono. Ingles ang mga rekording ng salamin at developer tools.',
          ),
        ),
        AppCard(
          child: Column(
            children: [
              PreferenceSwitch(
                label: t('Large controls', 'Malalaking kontrol'),
                description: t(
                  'Larger buttons and a simpler Home.',
                  'Mas malalaking pindutan at mas simpleng Simula.',
                ),
                value: s.largeControls,
                onChanged: c.busy
                    ? null
                    : (v) => c.saveSettings(s.copyWith(largeControls: v)),
              ),
              PreferenceSwitch(
                label: t('Vibration feedback', 'Panginginig'),
                description: t(
                  'Connection changes and starting or stopping tests.',
                  'Kapag nagbago ang koneksyon o nagsimula at huminto ang pagsubok.',
                ),
                value: s.haptics,
                onChanged: c.busy
                    ? null
                    : (v) => c.saveSettings(s.copyWith(haptics: v)),
              ),
              PreferenceSwitch(
                label: t('Dark appearance', 'Madilim na tema'),
                value: s.darkMode,
                onChanged: c.busy
                    ? null
                    : (v) => c.saveSettings(s.copyWith(darkMode: v)),
              ),
            ],
          ),
        ),
        AppCard(
          child: Column(
            children: [
              CompanionRow(
                title: t('Phone speech', 'Boses ng telepono'),
                icon: Icons.volume_up_outlined,
                onTap: () => openCompanionPage(
                  context,
                  c,
                  t('Phone speech', 'Boses ng telepono'),
                  () => PhoneSpeechSettings(c),
                ),
              ),
              const Divider(height: 1),
              CompanionRow(
                title: t('Session history', 'Tala ng pagsubok'),
                value: t(
                  'Review, export or delete',
                  'Tingnan, i-export o burahin',
                ),
                icon: Icons.history,
                onTap: () => showHistory(context, c),
              ),
              const Divider(height: 1),
              CompanionRow(
                title: 'Developer tools',
                value: 'Camera tests and demonstration',
                icon: Icons.code,
                onTap: () => showTools(context, c),
              ),
            ],
          ),
        ),
        PreferenceSwitch(
          label: t('Save test history', 'Itala ang mga pagsubok'),
          description: t(
            'On this phone only. No pictures or audio.',
            'Sa teleponong ito lang. Walang larawan o tunog.',
          ),
          value: s.saveReports,
          onChanged: c.busy || c.guidanceRunning
              ? null
              : (v) => c.saveSettings(s.copyWith(saveReports: v)),
        ),
        Text(
          t(
            'Research prototype for stationary tests. It cannot plan a route or tell you when to cross.',
            'Para sa pagsubok habang nakatigil. Hindi ito makapagbibigay ng ruta o senyas kung kailan tatawid.',
          ),
        ),
      ],
    );
  }
}

class PhoneSpeechSettings extends StatelessWidget {
  const PhoneSpeechSettings(this.c, {super.key});
  final CompanionController c;
  @override
  Widget build(BuildContext context) {
    final s = c.settings, t = s.tr;
    return CompanionBody(
      controller: c,
      children: [
        Text(
          t(
            'Phone prompts need an offline English voice. TalkBack can read every step even if a voice is missing.',
            'Kailangan ng offline na boses sa Filipino. Maaaring basahin ng TalkBack ang bawat hakbang.',
          ),
        ),
        PreferenceSwitch(
          label: t('Use phone speaker', 'Gamitin ang speaker ng telepono'),
          description: t(
            'Off uses a connected Bluetooth audio output. This does not change glasses clips.',
            'Kapag naka-off, gagamit ng Bluetooth audio. Hindi nito binabago ang boses ng salamin.',
          ),
          value: s.phoneSpeaker,
          onChanged: c.busy
              ? null
              : (v) => c.saveSettings(s.copyWith(phoneSpeaker: v)),
        ),
        PreferenceSwitch(
          label: t(
            'Pause automatic speech for TalkBack',
            'Ihinto ang awtomatikong pagbasa kapag may TalkBack',
          ),
          value: s.quietWithTalkBack,
          onChanged: c.busy
              ? null
              : (v) => c.saveSettings(s.copyWith(quietWithTalkBack: v)),
        ),
        PreferenceChoices<double>(
          title: t('Speech speed', 'Bilis ng pagsasalita'),
          value: s.speechRate,
          enabled: !c.busy,
          options: [
            if (![.3, .45, .65].contains(s.speechRate))
              (
                value: s.speechRate,
                label: t('Saved speed', 'Naka-save na bilis'),
                description: null,
              ),
            (value: .3, label: t('Slower', 'Mas mabagal'), description: null),
            (value: .45, label: t('Standard', 'Karaniwan'), description: null),
            (value: .65, label: t('Faster', 'Mas mabilis'), description: null),
          ],
          onChanged: (v) => c.saveSettings(s.copyWith(speechRate: v)),
        ),
        FilledButton(
          onPressed: c.testSpeech,
          child: Text(t('Test speech output', 'Subukan ang boses')),
        ),
        OutlinedButton(
          onPressed: c.silence,
          child: Text(t('Stop phone speech', 'Itigil ang boses ng telepono')),
        ),
      ],
    );
  }
}
