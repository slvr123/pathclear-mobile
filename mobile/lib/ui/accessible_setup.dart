import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../controllers/companion_controller.dart';
import '../model/device_state.dart';
import '../services/glasses_ble.dart';
import 'companion_components.dart';
import 'components.dart';
import 'glasses_network_card.dart';

void showSetup(BuildContext context, CompanionController c, {int step = 0}) {
  openCompanionPage(
    context,
    c,
    c.settings.tr('Glasses setup', 'Pag-setup ng salamin'),
    () => SetupPage(c, step),
  );
}

class ReadButton extends StatelessWidget {
  const ReadButton(
    this.controller,
    this.source,
    this.text, {
    super.key,
    this.label,
  });
  final CompanionController controller;
  final Reading source;
  final String text;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final t = controller.settings.tr;
    final playing = controller.reading == source;
    return OutlinedButton.icon(
      onPressed: playing
          ? controller.silence
          : () => controller.readAloud(text, source: source),
      icon: Icon(
        playing ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
      ),
      label: Text(
        playing
            ? t('Stop reading', 'Itigil ang pagbasa')
            : label ?? t('Read this step', 'Basahin ang hakbang'),
      ),
    );
  }
}

class AndroidAction extends StatelessWidget {
  const AndroidAction(this.method, this.label, {super.key});
  final String method, label;
  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: () async {
      try {
        await const MethodChannel('pathclear/tools').invokeMethod<void>(method);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Open Android settings manually.')),
          );
        }
      }
    },
    child: Text(label),
  );
}

class ConnectionActions extends StatelessWidget {
  const ConnectionActions(this.c, {super.key});
  final CompanionController c;
  @override
  Widget build(BuildContext context) {
    final t = c.settings.tr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c.connectionHelp case final message?) Text(message),
        FilledButton(
          onPressed: c.busy ? null : c.reconnect,
          child: Text(t('Reconnect glasses', 'Ikonekta muli ang salamin')),
        ),
        const SizedBox(height: 8),
        AndroidAction(
          'bluetooth',
          t('Open Bluetooth settings', 'Buksan ang Bluetooth'),
        ),
        const SizedBox(height: 8),
        AndroidAction(
          'permissions',
          t('Open app permissions', 'Mga pahintulot ng app'),
        ),
      ],
    );
  }
}

class HardwareStatus extends StatelessWidget {
  const HardwareStatus(this.c, {super.key});
  final CompanionController c;
  @override
  Widget build(BuildContext context) {
    final t = c.settings.tr;
    final d = c.device;
    final unknown = t('Unknown', 'Hindi alam');
    String ready(bool ok) => !d.connected
        ? unknown
        : ok
        ? t('Ready', 'Handa')
        : t('Unavailable', 'Hindi magamit');
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DeviceStatusLine(
            'Bluetooth',
            d.connected
                ? t('Connected', 'Nakakonekta')
                : t('Disconnected', 'Hindi nakakonekta'),
          ),
          DeviceStatusLine(t('Camera', 'Kamera'), ready(d.cameraReady)),
          DeviceStatusLine(
            t('Distance sensor', 'Sensor ng distansya'),
            ready(d.tofReady),
          ),
          DeviceStatusLine(
            t('Camera network', 'Network ng kamera'),
            !d.connected
                ? unknown
                : c.wifiSetup?.glassesIp == null
                ? t('No address', 'Walang address')
                : t('Address received', 'May address'),
          ),
          DeviceStatusLine(
            t('Glasses speaker', 'Speaker ng salamin'),
            c.speakerConfirmed
                ? t('Heard by user', 'Narinig ng gumagamit')
                : t('Unverified', 'Hindi pa nasusuri'),
          ),
          DeviceStatusLine(
            t('Battery', 'Baterya'),
            d.batteryLevel == null
                ? t('Not reported', 'Walang ulat')
                : '${d.batteryLevel}%',
          ),
          DeviceStatusLine(
            t('Current mode', 'Kasalukuyang mode'),
            switch (d.currentMode) {
              PerceptionMode.full => t('Phone', 'Telepono'),
              PerceptionMode.standalone => t('Glasses only', 'Salamin lang'),
              null => unknown,
            },
          ),
          if (c.wifiSetup?.thresholdMm case final mm?)
            DeviceStatusLine(
              t('Warning distance', 'Distansya ng babala'),
              '${mm / 1000} m',
            ),
        ],
      ),
    );
  }
}

class SetupPage extends StatefulWidget {
  const SetupPage(this.c, this.initialStep, {super.key});
  final CompanionController c;
  final int initialStep;
  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  late int step = widget.initialStep;
  bool narrate = false;

  @override
  void dispose() {
    // A phone speech test may still be playing when the user leaves setup.
    widget.c.silence();
    super.dispose();
  }

  Future<void> move(int next, String prompt) async {
    await widget.c.silence();
    if (!mounted) return;
    setState(() => step = next);
    if (narrate) {
      await widget.c.readAloud(prompt, source: Reading.step, automatic: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, t = c.settings.tr;
    final titles = [
      t('Connect Bluetooth', 'Ikonekta ang Bluetooth'),
      t('Join camera Wi-Fi', 'Kumonekta sa Wi-Fi ng kamera'),
      t('Check the sensors', 'Suriin ang mga sensor'),
      t('Check the speaker', 'Suriin ang speaker'),
    ];
    final instructions = [
      t(
        'Turn on your glasses and keep them nearby. Allow Nearby devices when Android asks. PathClear searches automatically.',
        'Buksan at ilapit ang salamin. Payagan ang Nearby devices kapag hiniling ng Android. Awtomatikong hahanapin ng PathClear ang salamin.',
      ),
      t(
        'Join PathClear-Glasses for the camera. If you already joined in Android, continue to the next step. An address alone does not confirm live video.',
        'Kumonekta sa PathClear-Glasses para sa kamera. Kung nakakonekta na sa Android, magpatuloy. Hindi patunay ng video ang address lang.',
      ),
      t(
        'Stand still. Check that the camera and distance sensor report ready. Use the distance check on Device to compare a reading with a known distance.',
        'Manatiling nakatigil. Tiyaking handa ang kamera at sensor. Sa Kagamitan, ihambing ang sukat sa alam na distansya.',
      ),
      t(
        'The phone test plays through your selected phone audio output. For the glasses, listen for the mode announcement when you power them on. Confirm only if you heard it.',
        'Ang pagsubok sa telepono ay para sa napiling audio nito. Pakinggan ang anunsyo ng mode kapag binuksan ang salamin. Kumpirmahin lang kung narinig ito.',
      ),
    ];
    String heading(int i) => t('Step ${i + 1} of 4', 'Hakbang ${i + 1} sa 4');
    String prompt(int i) {
      final help = i == 0 && !c.device.connected ? c.connectionHelp : null;
      return '${heading(i)}. ${titles[i]}. ${help ?? instructions[i]}';
    }

    void go(int i) => move(i, prompt(i));
    return KeyedSubtree(
      key: ValueKey(step),
      child: CompanionBody(
        controller: c,
        children: [
          Semantics(
            liveRegion: true,
            header: true,
            child: Text(
              '${heading(step)}. ${titles[step]}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          ExcludeSemantics(
            child: LinearProgressIndicator(value: (step + 1) / 4),
          ),
          Text(instructions[step]),
          ReadButton(c, Reading.step, prompt(step)),
          if (step < 3 || narrate)
            PreferenceSwitch(
              label: t(
                'Read the next steps aloud',
                'Basahin ang susunod na mga hakbang',
              ),
              description: c.settings.quietWithTalkBack
                  ? t(
                      'Automatic speech pauses for TalkBack.',
                      'Hihinto ang awtomatikong pagbasa kapag gumagamit ng TalkBack.',
                    )
                  : null,
              value: narrate,
              onChanged: (value) {
                setState(() => narrate = value);
                if (!value) c.silence();
              },
            ),
          if (step == 0) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                c.device.connected
                    ? t('Glasses connected', 'Nakakonekta ang salamin')
                    : t(
                        'Glasses disconnected',
                        'Hindi nakakonekta ang salamin',
                      ),
              ),
            ),
            if (!c.device.connected) ConnectionActions(c),
          ],
          if (step == 1) ...[
            GlassesNetworkCard(filipino: c.settings.filipino),
            AndroidAction('wifi', t('Open Wi-Fi settings', 'Buksan ang Wi-Fi')),
          ],
          if (step == 2) ...[
            HardwareStatus(c),
            ReadButton(
              c,
              Reading.device,
              c.deviceSummary,
              label: t('Read device status', 'Basahin ang katayuan'),
            ),
            OutlinedButton(
              onPressed: c.device.connected && !c.busy ? c.testDevice : null,
              child: Text(
                t('Refresh hardware status', 'Suriin muli ang kagamitan'),
              ),
            ),
          ],
          if (step == 3) ...[
            OutlinedButton(
              onPressed: c.testSpeech,
              child: Text(
                t('Test phone speech', 'Subukan ang boses ng telepono'),
              ),
            ),
            PreferenceSwitch(
              label: t(
                'I heard the glasses speaker',
                'Narinig ko ang speaker ng salamin',
              ),
              value: c.speakerConfirmed,
              onChanged: c.device.connected ? c.confirmSpeaker : null,
            ),
            if (!c.device.connected)
              Text(
                t(
                  'Connect the glasses to confirm their speaker.',
                  'Ikonekta ang salamin para makumpirma ang speaker.',
                ),
              ),
            Text(c.localizedReadiness),
          ],
          FilledButton(
            onPressed: () => step == 3 ? Navigator.pop(context) : go(step + 1),
            child: Text(
              step == 3 ? t('Close setup', 'Isara') : t('Next step', 'Susunod'),
            ),
          ),
          if (step > 0)
            OutlinedButton(
              onPressed: () => go(step - 1),
              child: Text(t('Previous step', 'Nakaraan')),
            ),
        ],
      ),
    );
  }
}

/// A manual comparison, never a silent correction to the hardware reading.
class DistanceCheck extends StatefulWidget {
  const DistanceCheck(this.c, {super.key});
  final CompanionController c;
  @override
  State<DistanceCheck> createState() => _DistanceCheckState();
}

class _DistanceCheckState extends State<DistanceCheck> {
  int target = 1000;
  String? result;
  void measure() {
    final c = widget.c, t = c.settings.tr;
    c.stopReading();
    final sample = c.wifiSetup?.distance.value;
    final mm = sample?.mm;
    if (!c.device.connected ||
        !c.device.tofReady ||
        sample?.status != RangeStatus.valid ||
        mm == null) {
      setState(
        () => result = t(
          'No fresh reading. Check the sensor and try again.',
          'Walang bagong sukat. Suriin ang sensor at subukang muli.',
        ),
      );
      return;
    }
    final delta = mm - target;
    setState(
      () => result = t(
        'Measured $mm mm. Difference $delta mm.',
        'Sukat na $mm mm. Pagkakaiba na $delta mm.',
      ),
    );
    if (c.settings.saveReports) c.recordComparison(target, mm);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, t = c.settings.tr;
    return CompanionBody(
      controller: c,
      children: [
        Text(
          t(
            'While stationary, place a flat target at a measured distance from the sensor. Ask a companion to help position it. This check does not change calibration.',
            'Habang nakatigil, maglagay ng patag na bagay sa sinukat na layo mula sa sensor. Magpatulong sa kasama. Hindi nito binabago ang pagkakalibrate.',
          ),
        ),
        PreferenceChoices<int>(
          title: t('Known distance', 'Tiyak na layo'),
          value: target,
          options: [
            for (final mm in [500, 1000, 1500, 2000])
              (value: mm, label: '${mm / 1000} m', description: null),
          ],
          onChanged: (v) {
            c.stopReading();
            setState(() {
              target = v;
              result = null;
            });
          },
        ),
        FilledButton(
          onPressed: measure,
          child: Text(t('Take a reading', 'Kumuha ng sukat')),
        ),
        if (result != null) ...[
          Semantics(liveRegion: true, child: Text(result!)),
          ReadButton(
            c,
            Reading.measurement,
            result!,
            label: t('Read measurement', 'Basahin ang sukat'),
          ),
        ],
      ],
    );
  }
}
