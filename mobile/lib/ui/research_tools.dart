import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import '../services/session_log.dart';
import 'companion_components.dart';
import 'components.dart';
import 'developer_view.dart';
import 'image_model_test_page.dart';
import 'phone_camera_test_page.dart';

void showTools(BuildContext context, CompanionController c) =>
    openCompanionPage(context, c, 'Developer tools', () => ResearchTools(c));
void showHistory(BuildContext context, CompanionController c) =>
    openCompanionPage(
      context,
      c,
      c.settings.tr('Session history', 'Tala ng pagsubok'),
      () => HistoryPage(c),
    );

class ResearchTools extends StatelessWidget {
  const ResearchTools(this.c, {super.key});
  final CompanionController c;

  Future<void> _test(BuildContext context, TestSource source) async {
    if (c.guidanceRunning || c.busy) return;
    final log = c.settings.saveReports ? c.log : null;
    log?.begin(source);
    final page = switch (source) {
      TestSource.phoneCamera => PhoneCameraTestPage(onResult: log?.frame),
      TestSource.photo => ImageModelTestPage(onResult: log?.frame),
      TestSource.sample => Scaffold(
        appBar: AppBar(title: const Text('Offline testing')),
        body: SafeArea(
          child: DeveloperView(
            controller: c,
            offline: true,
            onResult: log?.frame,
          ),
        ),
      ),
      TestSource.simulation => DemoPage(c),
      _ => throw ArgumentError('Not a diagnostic test'),
    };
    try {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => page));
    } finally {
      if (log?.current?.source == source) log?.finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = !c.guidanceRunning && !c.busy;
    return PageBody(
      children: [
        const SectionTitle('Glasses camera'),
        AppCard(
          child: CompanionRow(
            title: 'Developer view',
            icon: Icons.videocam_outlined,
            value: c.device.connected
                ? 'Video, masks and sensor readings'
                : 'Connect glasses over Bluetooth first',
            onTap: !c.device.connected || c.busy
                ? null
                : () => openCompanionPage(
                    context,
                    c,
                    'Developer view',
                    () => DeveloperView(controller: c, offline: false),
                  ),
          ),
        ),
        const SectionTitle('Independent tests'),
        Text(
          c.guidanceRunning
              ? 'Stop the live test before opening a separate test.'
              : 'These tests never send commands to the glasses.',
        ),
        AppCard(
          child: Column(
            children: [
              for (final item in [
                (
                  TestSource.sample,
                  Icons.layers_outlined,
                  'Offline testing',
                  'Inspect the bundled sample and mask',
                ),
                (
                  TestSource.photo,
                  Icons.image_outlined,
                  'Test model with an image',
                  'Choose a photo or try the sample',
                ),
                (
                  TestSource.phoneCamera,
                  Icons.camera_alt_outlined,
                  'Test with phone camera',
                  'Single frame or repeated analysis',
                ),
                (
                  TestSource.simulation,
                  Icons.play_circle_outline,
                  'Demonstration',
                  'Practice with simulated alerts',
                ),
              ])
                CompanionRow(
                  title: item.$3,
                  icon: item.$2,
                  value: item.$4,
                  onTap: enabled ? () => _test(context, item.$1) : null,
                ),
            ],
          ),
        ),
        OutlinedButton(
          onPressed: () => showHistory(context, c),
          child: const Text('Session history and CSV'),
        ),
        Text(
          c.settings.saveReports
              ? 'Timing and class labels are saved locally when you close a test.'
              : 'Session logging is off. Enable it in Settings.',
        ),
      ],
    );
  }
}

/// Explicit, user-paced examples. No camera, sensor or Bluetooth transport.
class DemoPage extends StatefulWidget {
  const DemoPage(this.c, {super.key});
  final CompanionController c;
  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  int? index;
  @override
  void dispose() {
    widget.c.silence();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, t = c.settings.tr;
    final examples = [
      ('obstacle', t('Obstacle ahead.', 'May hadlang sa harap.')),
      ('person', t('Person ahead.', 'May tao sa harap.')),
      ('vehicle', t('Vehicle ahead.', 'May sasakyan sa harap.')),
      (
        'link_loss',
        t('Bluetooth disconnected.', 'Nadiskonekta ang Bluetooth.'),
      ),
    ];
    final prefix = t('Simulation only.', 'Halimbawa lamang.');
    return Scaffold(
      appBar: AppBar(title: Text(t('Demonstration', 'Pagsasanay'))),
      body: SafeArea(
        child: PageBody(
          children: [
            SectionTitle(
              prefix,
              subtitle: t(
                'Practice while stationary. These examples do not describe your surroundings.',
                'Manatiling nakatigil. Hindi ito paglalarawan ng paligid mo.',
              ),
            ),
            if (index != null) Text('$prefix ${examples[index!].$2}'),
            ListenableBuilder(
              listenable: c,
              builder: (_, _) => c.error == null
                  ? const SizedBox.shrink()
                  : Semantics(liveRegion: true, child: Text(c.error!)),
            ),
            for (final (i, example) in examples.indexed)
              OutlinedButton(
                onPressed: () {
                  setState(() => index = i);
                  if (c.log.current?.source == TestSource.simulation) {
                    c.log.alert(example.$1);
                  }
                  c.readAloud('$prefix ${example.$2}');
                },
                child: Text(
                  "${t('Play example', 'Pakinggan ang halimbawa')} · ${example.$2}",
                ),
              ),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('End demonstration', 'Tapusin ang pagsasanay')),
            ),
          ],
        ),
      ),
    );
  }
}

class HistoryPage extends StatefulWidget {
  const HistoryPage(this.c, {super.key});
  final CompanionController c;
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  bool saving = false;
  String? message;
  Future<void> export() async {
    final c = widget.c, t = c.settings.tr;
    setState(() {
      saving = true;
      message = null;
    });
    try {
      final saved = await c.log.export();
      message = saved
          ? t('CSV saved.', 'Nai-save ang CSV.')
          : t('Save canceled.', 'Kinansela ang pag-save.');
    } catch (_) {
      message = t(
        'Could not save. Choose a writable folder and try again.',
        'Hindi na-save. Pumili ng ibang folder at subukang muli.',
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> clear() async {
    final c = widget.c, t = c.settings.tr;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Delete saved sessions?', 'Burahin ang mga tala?')),
        content: Text(
          t(
            'This removes local reports. Exported files are unchanged.',
            'Mabubura ang mga lokal na tala. Mananatili ang mga na-export na file.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('Cancel', 'Kanselahin')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('Delete', 'Burahin')),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await c.log.clear();
      if (mounted) setState(() => message = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, log = c.log, t = c.settings.tr;
    return ListenableBuilder(
      listenable: log,
      builder: (context, _) => PageBody(
        children: [
          Text(
            t(
              'Last 20 completed sessions. Totals include all frames. Each session retains the latest 200 entries. No images or audio.',
              'Huling 20 pagsubok at pinakabagong 200 tala ng bawat isa. Kasama sa bilang ang lahat ng frame. Walang larawan o tunog.',
            ),
          ),
          if (log.storageError)
            Semantics(
              liveRegion: true,
              child: Text(
                t(
                  'Storage error. History may be incomplete.',
                  'May problema sa imbakan. Maaaring kulang ang tala.',
                ),
              ),
            ),
          if (message != null)
            Semantics(liveRegion: true, child: Text(message!)),
          if (c.guidanceRunning)
            Text(
              t(
                'Stop the test before saving a file.',
                'Itigil muna ang pagsubok bago mag-save.',
              ),
            ),
          if (log.history.isEmpty)
            Text(
              t('No completed sessions yet.', 'Wala pang natapos na pagsubok.'),
            )
          else ...[
            FilledButton.icon(
              onPressed: saving || c.guidanceRunning ? null : export,
              icon: const Icon(Icons.save_alt),
              label: Text(t('Save CSV report', 'I-save ang CSV')),
            ),
            OutlinedButton(
              onPressed: saving || c.guidanceRunning ? null : clear,
              child: Text(t('Delete history', 'Burahin ang tala')),
            ),
            for (final run in log.history)
              AppCard(
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(switch (run.source) {
                    TestSource.simulation => t('Simulation', 'Halimbawa'),
                    TestSource.glassesPreview => t(
                      'Camera preview',
                      'Video ng salamin',
                    ),
                    TestSource.glasses => t(
                      'Live glasses test',
                      'Pagsubok ng salamin',
                    ),
                    TestSource.sample => t(
                      'Offline sample',
                      'Halimbawang larawan',
                    ),
                    TestSource.photo => t('Photo test', 'Larawan'),
                    TestSource.phoneCamera => t(
                      'Phone camera',
                      'Kamera ng telepono',
                    ),
                    TestSource.distanceCheck => t(
                      'Distance check',
                      'Pagsukat ng distansya',
                    ),
                  }),
                  subtitle: Text(
                    '${run.started.toLocal().toString().split('.').first} · ${run.ended!.difference(run.started).inSeconds} s',
                  ),
                  children: [
                    if (run.source == TestSource.glasses ||
                        run.source == TestSource.glassesPreview) ...[
                      DeviceStatusLine(
                        t('Alert commands', 'Mga utos ng babala'),
                        '${run.alerts}',
                      ),
                      DeviceStatusLine(
                        t('Bluetooth losses', 'Naputol na Bluetooth'),
                        '${run.interruptions}',
                      ),
                    ],
                    if (run.source == TestSource.simulation)
                      DeviceStatusLine(
                        t('Simulated examples', 'Mga halimbawa'),
                        '${run.alerts}',
                      ),
                    if (run.frames > 0) ...[
                      DeviceStatusLine(
                        t('Frames', 'Mga frame'),
                        '${run.frames}',
                      ),
                      DeviceStatusLine(
                        t('Mean inference', 'Karaniwang oras'),
                        '${run.mean} ms',
                      ),
                    ],
                    Text(
                      t(
                        'Latest events. Export for all saved entries.',
                        'Huling mga tala. I-export para sa lahat ng naka-save.',
                      ),
                    ),
                    for (final row in run.rows.reversed.take(10))
                      DeviceStatusLine(
                        DateTime.parse(
                          row.first,
                        ).toLocal().toString().substring(11, 19),
                        '${row[1]} · ${row[2]}${row[3].isEmpty ? '' : ' · ${row[3]} ms'}',
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
