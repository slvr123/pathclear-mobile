import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../controllers/app_controller.dart';
import '../model/voice_command.dart';
import '../model/segmentation.dart';
import '../services/esp32_camera.dart';
import 'components.dart';
import 'mask_preview.dart';
import 'theme.dart';

class CameraPage extends StatefulWidget {
  const CameraPage({
    super.key,
    required this.controller,
    this.createRemote,
    this.phoneOnly = false,
    this.onResult,
  });
  final AppController controller;
  final Esp32Camera Function()? createRemote;
  final bool phoneOnly;
  final ValueChanged<Analysis>? onResult;
  @override
  State<CameraPage> createState() => CameraPageState();
}

class CameraPageState extends State<CameraPage> with WidgetsBindingObserver {
  CameraController? camera;
  Esp32Camera? remote;
  Timer? freshness;
  int generation = 0;
  bool connecting = false, capturing = false, running = false, picking = false;
  String input = 'ESP32';
  Uint8List? remoteFrame;
  DateTime? receivedAt;
  double opacity = .45;
  @override
  void initState() {
    super.initState();
    if (widget.phoneOnly) input = 'Phone';
    WidgetsBinding.instance.addObserver(this);
    freshness = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.controller.analyzedAt != null) {
        setState(() {});
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden ||
            state == AppLifecycleState.detached) &&
        !picking) {
      stop();
    }
  }

  void stop({bool rebuild = true}) {
    generation++;
    running = false;
    connecting = false;
    widget.controller.discardPendingResult();
    final old = camera;
    camera = null;
    if (old != null) {
      unawaited(old.dispose());
    }
    remote?.close();
    remote = null;
    remoteFrame = null;
    receivedAt = null;
    unawaited(widget.controller.stopSpeech());
    if (mounted && rebuild) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    freshness?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    stop(rebuild: false);
    super.dispose();
  }

  Future<void> connect() async {
    if (connecting || capturing || widget.controller.busy) {
      return;
    }
    final token = ++generation;
    setState(() => connecting = true);
    CameraController? pending;
    try {
      if (input == 'ESP32') {
        cameraFrameUri(widget.controller.settings.cameraAddress);
        remote?.close();
        remote = widget.createRemote?.call() ?? Esp32Camera();
        final frame = await remote!.capture(
          widget.controller.settings.cameraAddress,
        );
        if (!mounted || token != generation) {
          return;
        }
        remoteFrame = frame;
        receivedAt = DateTime.now();
      } else {
        final cameras = await availableCameras();
        if (!mounted || token != generation) {
          return;
        }
        if (cameras.isEmpty) {
          throw StateError(
            'No camera found on this device. Try a photo instead.',
          );
        }
        final selected = cameras.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first,
        );
        pending = CameraController(
          selected,
          ResolutionPreset.medium,
          enableAudio: false,
        );
        await pending.initialize();
        if (!mounted || token != generation) {
          await pending.dispose();
          return;
        }
        camera = pending;
      }
      if (mounted && token == generation) {
        unawaited(
          widget.controller.feedback(
            input == 'ESP32'
                ? 'ESP32 stream connected. A camera frame was received.'
                : 'Phone camera ready.',
          ),
        );
      }
    } catch (error) {
      if (pending != null && pending != camera) {
        await pending.dispose();
      }
      if (mounted && token == generation) {
        remote?.close();
        remote = null;
        remoteFrame = null;
        widget.controller.reportError(error);
        unawaited(
          widget.controller.feedback(
            'Camera connection failed. ${widget.controller.error}',
          ),
        );
      }
    } finally {
      if (mounted && token == generation) {
        setState(() => connecting = false);
      }
    }
  }

  bool get connected =>
      camera?.value.isInitialized == true ||
      (remote != null && remoteFrame != null);
  Future<void> capture(int token, {bool revealResult = true}) async {
    if (capturing || widget.controller.busy || !connected) {
      return;
    }
    setState(() => capturing = true);
    try {
      final bytes = input == 'ESP32'
          ? await remote!.capture(widget.controller.settings.cameraAddress)
          : await (await camera!.takePicture()).readAsBytes();
      if (!mounted || token != generation) {
        return;
      }
      if (input == 'ESP32') {
        setState(() {
          remoteFrame = bytes;
          receivedAt = DateTime.now();
        });
      }
      final previous = widget.controller.analyzedAt;
      await widget.controller.analyzeImage(
        bytes,
        input == 'ESP32' ? 'ESP32 camera' : 'Phone camera',
      );
      if (!mounted || token != generation) return;
      if (widget.controller.analyzedAt == previous) {
        stop();
        unawaited(
          widget.controller.feedback(
            'Analysis stopped. ${widget.controller.error ?? 'No result available.'}',
          ),
        );
      } else {
        widget.onResult?.call(widget.controller.analysis!);
        if (!widget.phoneOnly || !revealResult) return;
        final scroll = PrimaryScrollController.maybeOf(context);
        if (scroll != null && scroll.hasClients) scroll.jumpTo(0);
      }
    } catch (error) {
      if (mounted && token == generation) {
        widget.controller.reportError(error);
        stop();
        unawaited(
          widget.controller.feedback(
            'Camera disconnected. ${widget.controller.error}',
          ),
        );
      }
    } finally {
      capturing = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  Future<void> repeat() async {
    if (running || !connected) {
      return;
    }
    final token = generation;
    setState(() => running = true);
    var firstFrame = true;
    while (mounted && running && token == generation) {
      await capture(token, revealResult: firstFrame);
      firstFrame = false;
      if (!mounted || !running || token != generation) {
        break;
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
  }

  Future<void> handleVoice(VoiceCommand command) async {
    if (command == VoiceCommand.disconnect) {
      stop();
      await widget.controller.feedback('Camera stopped and disconnected.');
      return;
    }
    if (connecting || capturing || widget.controller.busy || picking) {
      await widget.controller.feedback(
        'A frame is still being processed. Please wait, or say stop camera.',
      );
      return;
    }
    if (command == VoiceCommand.connectEsp32 ||
        command == VoiceCommand.connectPhone) {
      stop();
      setState(
        () => input = command == VoiceCommand.connectEsp32 ? 'ESP32' : 'Phone',
      );
      await connect();
      return;
    }
    if (!connected) {
      await connect();
    }
    if (!mounted || !connected) {
      return;
    }
    if (command == VoiceCommand.startAnalysis) {
      if (!running) {
        unawaited(repeat());
      }
      await widget.controller.feedback(
        'Repeated analysis started. Say stop camera to stop.',
      );
    } else if (command == VoiceCommand.analyze) {
      if (running) {
        await widget.controller.feedback(
          'Repeated analysis is already running.',
        );
        return;
      }
      final previous = widget.controller.analyzedAt;
      await capture(generation);
      if (mounted && widget.controller.analyzedAt != previous) {
        await widget.controller.feedback(
          widget.controller.analysis!.spokenSummary,
        );
      }
    }
  }

  Future<void> pickPhoto() async {
    stop();
    final token = generation;
    setState(() => picking = true);
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null || !mounted || token != generation) {
        return;
      }
      if (await file.length() > 20 * 1024 * 1024) {
        throw const FormatException('Choose an image smaller than 20 MB.');
      }
      final bytes = await file.readAsBytes();
      if (!mounted || token != generation) {
        return;
      }
      await widget.controller.analyzeImage(bytes, 'Photo');
    } catch (error) {
      if (mounted && token == generation) {
        widget.controller.reportError(error);
      }
    } finally {
      if (mounted) {
        setState(() => picking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final age = c.analyzedAt == null
        ? null
        : DateTime.now().difference(c.analyzedAt!).inSeconds;
    final disabled = connecting || capturing || c.busy || running || picking;
    final stopButton = TextButton.icon(
      onPressed: stop,
      icon: const Icon(Icons.stop_circle_outlined),
      label: const Text('Stop and disconnect'),
    );
    final result = c.analysis == null
        ? null
        : AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Latest result · ${c.source}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${age ?? 0}s ago · ${c.analysis!.inferenceMs} ms inference${(age ?? 0) > 5 ? ' · Older frame' : ''}',
                ),
                const SizedBox(height: 12),
                MaskPreview.overlay(result: c.analysis!, opacity: opacity),
                if (widget.phoneOnly && connected) stopButton,
                const SizedBox(height: 8),
                const Text(
                  'Overlay on the analyzed frame. This is not a live view.',
                ),
                Slider(
                  value: opacity,
                  label: '${(opacity * 100).round()}% overlay',
                  semanticFormatterCallback: (value) =>
                      '${(value * 100).round()} percent overlay',
                  onChanged: (value) => setState(() => opacity = value),
                ),
                const Text('Percentages show image area, not confidence.'),
                if (!widget.phoneOnly)
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: () => c.speak(c.analysis!.spokenSummary),
                        icon: const Icon(Icons.volume_up_outlined),
                        label: const Text('Speak result'),
                      ),
                      TextButton(
                        onPressed: c.stopSpeech,
                        child: const Text('Stop speech'),
                      ),
                    ],
                  ),
              ],
            ),
          );
    return PageBody(
      children: [
        if (widget.phoneOnly && result != null)
          result
        else
          SectionTitle(
            widget.phoneOnly
                ? 'Try your surroundings'
                : 'Photo & camera testing',
            subtitle: widget.phoneOnly
                ? 'Camera testing stops when you leave this screen.'
                : 'Diagnostic input. This screen stops capture when closed or backgrounded.',
          ),
        if (widget.phoneOnly && c.error != null)
          Semantics(liveRegion: true, child: Text(c.error!)),
        if (kIsWeb)
          const AppCard(
            child: Text(
              'Browser UI preview. Model inference is available in the Android app.',
            ),
          ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!widget.phoneOnly)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in ['ESP32', 'Phone'])
                      ChoiceChip(
                        label: Text(option),
                        selected: input == option,
                        onSelected: disabled
                            ? null
                            : (_) {
                                stop();
                                setState(() => input = option);
                              },
                      ),
                  ],
                ),
              const SizedBox(height: 16),
              if (camera?.value.isInitialized == true)
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: camera!.value.aspectRatio,
                    child: CameraPreview(camera!),
                  ),
                )
              else if (remoteFrame != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        remoteFrame!,
                        gaplessPlayback: true,
                        errorBuilder: (_, error, stack) => const Text(
                          'The received frame could not be displayed. Reconnect the camera.',
                        ),
                      ),
                    ),
                    Text(
                      'ESP32 stream frame · ${DateTime.now().difference(receivedAt!).inSeconds}s ago',
                    ),
                  ],
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: paper,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.camera_alt_outlined,
                        size: 42,
                        color: green,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        input == 'ESP32'
                            ? (remote == null
                                  ? 'Set the camera address in Device, then connect.'
                                  : 'Waiting for the first stream frame...')
                            : 'Camera is off. Tap Start camera when ready.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              if (!connected)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: disabled || kIsWeb ? null : connect,
                    icon: const Icon(Icons.power_settings_new),
                    label: Text(
                      connecting
                          ? 'Connecting...'
                          : input == 'Phone'
                          ? 'Start camera'
                          : 'Connect ESP32',
                    ),
                  ),
                ),
              if (connected) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: disabled ? null : () => capture(generation),
                      child: const Text('Analyze frame'),
                    ),
                    OutlinedButton(
                      onPressed: disabled ? null : repeat,
                      child: const Text('Start repeated analysis'),
                    ),
                  ],
                ),
                if (!widget.phoneOnly || result == null) stopButton,
              ],
              if (running)
                const Text(
                  'Repeated analysis is on. Each frame finishes before the next begins.',
                ),
              if (!widget.phoneOnly)
                OutlinedButton.icon(
                  onPressed: disabled || kIsWeb ? null : pickPhoto,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Choose a photo'),
                ),
            ],
          ),
        ),
        if (c.busy)
          const LinearProgressIndicator(semanticsLabel: 'Analyzing image'),
        if (!widget.phoneOnly && result != null) result,
        const Text(
          'Distance unavailable · Stairs, crosswalks and uneven pavement are not detected yet.',
          style: TextStyle(color: Color(0xff5d665e), height: 1.5),
        ),
      ],
    );
  }
}
