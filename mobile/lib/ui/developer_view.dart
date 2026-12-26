import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import '../controllers/live_perception_controller.dart';
import '../model/segmentation.dart';
import '../services/glasses_ble.dart';
import '../services/glasses_guidance.dart';
import 'companion_components.dart';
import 'components.dart';
import 'live_controls.dart';
import 'mask_preview.dart';

enum _Layer {
  original('Original'),
  overlay('Overlay'),
  mask('Mask');

  const _Layer(this.label);
  final String label;
}

class DeveloperView extends StatefulWidget {
  const DeveloperView({
    super.key,
    required this.controller,
    required this.offline,
    this.createSession,
    this.onResult,
  });
  final CompanionController controller;
  final bool offline;
  final ValueChanged<Analysis>? onResult;
  final LivePerceptionController Function()? createSession;

  @override
  State<DeveloperView> createState() => _DeveloperViewState();
}

class _DeveloperViewState extends State<DeveloperView>
    with WidgetsBindingObserver {
  late final LivePerceptionController session;
  late _Layer layer;
  DateTime? recorded;
  void recordResult() {
    if (session.analyzedFrameAt == null ||
        recorded == session.analyzedFrameAt ||
        session.result == null) {
      return;
    }
    recorded = session.analyzedFrameAt;
    widget.onResult?.call(session.result!);
  }

  String? address;
  late final GlassesGuidance? live;

  GlassesWifiSetup? get link =>
      !widget.offline && widget.controller.device.connected
      ? widget.controller.wifiSetup
      : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    layer = widget.offline ? _Layer.overlay : _Layer.original;
    live = widget.offline ? null : widget.controller.live;
    session =
        live?.video ??
        widget.createSession?.call() ??
        LivePerceptionController(offline: widget.offline);
    if (widget.onResult != null) session.addListener(recordResult);
    address = link?.glassesIp;
    if (live != null) {
      widget.controller.previewLogging(true);
      live!.preview(true);
    } else {
      session.connect(address);
    }
  }

  @override
  void didUpdateWidget(DeveloperView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = link?.glassesIp;
    if (address != next) {
      address = next;
      if (live == null) session.connect(next);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      session.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    session.removeListener(recordResult);
    if (live == null) {
      session.dispose();
    } else {
      live!.preview(false);
      widget.controller.previewLogging(false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final offline = widget.offline;
      final result = session.result;
      final wifi = link;
      final hasSource = offline || address != null;
      final threshold = wifi?.thresholdMm;
      final selected = widget.controller.settings.warningDistance.meters;
      final status = offline ? 'Offline testing' : 'Glasses camera';
      final subtitle = offline
          ? 'Sample image · No sensor data or audio'
          : wifi == null
          ? 'Bluetooth disconnected'
          : address == null
          ? 'Waiting for glasses Wi-Fi'
          : session.streaming
          ? 'Live video · Fast-SCNN'
          : session.cameraError != null
          ? 'Stream unavailable'
          : 'Waiting for video';
      final scheme = Theme.of(context).colorScheme;
      final header = Row(
        children: [
          Icon(
            offline ? Icons.photo_library_outlined : Icons.videocam_outlined,
            color: scheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    session.paused ? '$status · Paused' : status,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  session.paused
                      ? 'Frame frozen. Restart to continue.'
                      : subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
      final compact = hasSource && MediaQuery.sizeOf(context).height < 610;
      final preview = ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ColoredBox(
          color: Colors.black,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 400),
            child: _preview(result),
          ),
        ),
      );
      return PageBody(
        children: [
          if (!compact) header,
          if (!hasSource)
            const Text(
              'Connect the glasses over Bluetooth and join their Wi-Fi to start live video.',
            )
          else ...[
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final option in _Layer.values)
                  Semantics(
                    selected: option == layer,
                    child: TextButton(
                      onPressed: () => setState(() => layer = option),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(84, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        backgroundColor: option == layer
                            ? scheme.primary
                            : scheme.surfaceContainerLowest,
                        foregroundColor: option == layer
                            ? scheme.onPrimary
                            : scheme.onSurface,
                      ),
                      child: Text(option.label),
                    ),
                  ),
              ],
            ),
            if (session.cameraError != null)
              Semantics(liveRegion: true, child: Text(session.cameraError!))
            else if (result != null && layer != _Layer.original)
              MaskPreview(result: result, child: preview)
            else
              preview,
            if (compact) header,
            if (session.modelError != null)
              Semantics(liveRegion: true, child: Text(session.modelError!)),
            Wrap(
              alignment: WrapAlignment.spaceEvenly,
              spacing: 4,
              runSpacing: 6,
              children: [
                TextButton.icon(
                  onPressed: session.paused || session.cameraError != null
                      ? null
                      : () {
                          if (live?.active == true) {
                            widget.controller.stopGuidance();
                          }
                          session.pause();
                        },
                  icon: const Icon(Icons.pause_rounded),
                  label: const Text('Pause'),
                ),
                TextButton.icon(
                  onPressed: session.restart,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Restart'),
                ),
                TextButton.icon(
                  onPressed: session.paused ? null : session.rotate,
                  icon: const Icon(Icons.rotate_right),
                  label: Text(
                    'Rotate ${session.turns * 90}°',
                    semanticsLabel:
                        'Rotate clockwise. Currently ${session.turns * 90} degrees',
                  ),
                ),
              ],
            ),
          ],
          if (live != null)
            LiveControls(controller: widget.controller, inPreview: true),
          if (result != null && layer == _Layer.original) MaskLegend(result),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('Measurements'),
                if (wifi == null || !widget.controller.device.tofReady)
                  DeviceStatusLine(
                    'ToF distance',
                    offline ? 'Offline' : 'Unavailable',
                  )
                else
                  ValueListenableBuilder<RangeSample>(
                    valueListenable: wifi.distance,
                    builder: (_, sample, _) => DeviceStatusLine(
                      'ToF distance',
                      switch (sample.status) {
                        RangeStatus.missing => 'No reading',
                        RangeStatus.invalid => 'Invalid or out of range',
                        RangeStatus.stale => 'Stale',
                        RangeStatus.valid => _meters(sample.mm!),
                      },
                    ),
                  ),
                DeviceStatusLine(
                  'Warning threshold',
                  offline
                      ? '${selected.toStringAsFixed(2)} m (phone setting)'
                      : threshold == null
                      ? 'Unknown'
                      : _meters(threshold),
                ),
                if (!offline && threshold != (selected * 1000).round())
                  DeviceStatusLine(
                    'Phone setting',
                    '${selected.toStringAsFixed(2)} m',
                  ),
                if (!offline)
                  const Text(
                    'ToF measures one forward distance, independent of the camera classes.',
                    style: TextStyle(fontSize: 14),
                  ),
                const Divider(),
                DeviceStatusLine(
                  'Camera FPS',
                  offline
                      ? 'Still image'
                      : session.fps?.toStringAsFixed(1) ?? 'Unavailable',
                ),
                DeviceStatusLine(
                  'Inference time',
                  result == null ? 'Unavailable' : '${result.inferenceMs} ms',
                ),
                DeviceStatusLine(
                  'Wi-Fi',
                  offline
                      ? 'Not in use'
                      : session.streaming
                      ? 'Streaming'
                      : address == null
                      ? 'Disconnected'
                      : 'Address reported · $address',
                ),
                DeviceStatusLine(
                  'Bluetooth',
                  offline
                      ? 'Not in use'
                      : wifi == null
                      ? 'Disconnected'
                      : 'Connected',
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  String _meters(int mm) => '${(mm / 1000).toStringAsFixed(3)} m';

  Widget _preview(Analysis? result) {
    if (layer == _Layer.original && (!session.paused || result == null)) {
      return ValueListenableBuilder(
        valueListenable: session.original,
        builder: (context, bytes, _) => bytes == null
            ? _waiting()
            : RotatedBox(
                quarterTurns: session.turns,
                child: Image.memory(
                  bytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  semanticLabel: widget.offline
                      ? 'Original sample image'
                      : 'Original glasses camera frame',
                  errorBuilder: (_, _, _) => _message('Invalid camera frame'),
                ),
              ),
      );
    }
    if (result == null) return _waiting();
    final pixels = switch (layer) {
      _Layer.original => result.image,
      _Layer.overlay => result.blended!,
      _Layer.mask => result.overlay,
    };
    return AspectRatio(
      aspectRatio: result.width / result.height,
      child: Image.memory(
        pixels,
        key: ValueKey(layer),
        fit: BoxFit.contain,
        gaplessPlayback: true,
        semanticLabel: '${layer.label} of the analyzed frame',
      ),
    );
  }

  Widget _waiting() => _message(
    session.paused
        ? 'Paused'
        : session.modelError != null
        ? 'Select Original for the camera image'
        : session.original.value == null
        ? 'Waiting for image'
        : 'Analyzing frame…',
  );

  Widget _message(String text) => SizedBox(
    height: 175,
    child: Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white),
      ),
    ),
  );
}
