import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../model/segmentation.dart';
import '../services/engine.dart';
import 'components.dart';

/// A diagnostic session owns its interpreter and never feeds walking guidance.
class ImageModelTestPage extends StatefulWidget {
  const ImageModelTestPage({super.key, this.engineFactory, this.pickImage});
  final SegmentationEngine Function()? engineFactory;
  final Future<XFile?> Function()? pickImage;

  @override
  State<ImageModelTestPage> createState() => _ImageModelTestPageState();
}

class _ImageModelTestPageState extends State<ImageModelTestPage> {
  SegmentationEngine? _engine;
  Analysis? _result;
  String? _error;
  String _source = '';
  bool _busy = false;
  double _opacity = .45;

  Future<void> _analyze({bool sample = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      late Uint8List bytes;
      if (sample) {
        final asset = await rootBundle.load('assets/reference/source_rgb.png');
        bytes = asset.buffer.asUint8List(
          asset.offsetInBytes,
          asset.lengthInBytes,
        );
      } else {
        final file =
            await (widget.pickImage?.call() ??
                ImagePicker().pickImage(source: ImageSource.gallery));
        if (file == null || !mounted) return;
        if (await file.length() > 20 * 1024 * 1024) {
          throw const FormatException('Choose an image smaller than 20 MB.');
        }
        bytes = await file.readAsBytes();
      }
      if (!mounted) return;
      setState(() {
        _result = null;
      });
      final engine = _engine ??= (widget.engineFactory ?? createEngine)();
      await engine.initialize();
      if (!mounted) return;
      final result = await engine.analyze(bytes);
      if (!mounted) return;
      setState(() {
        _result = result;
        _source = sample ? 'Bundled sample' : 'Selected photo';
      });
    } catch (error) {
      if (!mounted) return;
      _engine?.dispose();
      _engine = null;
      setState(() {
        _result = null;
        _error =
            'Image test failed. ${error.toString().replaceFirst(RegExp(r"^(Bad state|FormatException|PlatformException):\s*"), "")}';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _engine?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Image model test')),
    body: SafeArea(
      child: PageBody(
        children: [
          const SectionTitle(
            'Try a scene photo',
            subtitle: 'Inspect the model\'s predictions on a photo.',
          ),
          const Text('Processed on this phone. No uploads or saved history.'),
          if (kIsWeb)
            const Text(
              'Open the Android app to run the model. This browser supports interface preview only.',
            ),
          FilledButton.icon(
            onPressed: _busy || kIsWeb ? null : () => _analyze(),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Choose an image'),
          ),
          OutlinedButton(
            onPressed: _busy || kIsWeb ? null : () => _analyze(sample: true),
            child: const Text('Try bundled sample'),
          ),
          const Text('JPEG or PNG recommended. Up to 20 MB and 24 megapixels.'),
          if (_busy) ...[
            const LinearProgressIndicator(semanticsLabel: 'Processing image'),
            Semantics(
              liveRegion: true,
              child: const Text(
                'Processing image. The first run also loads the model.',
              ),
            ),
          ],
          if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
          if (_result case final result?)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'Result: $_source',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text('${result.inferenceMs} ms model inference'),
                  const SizedBox(height: 12),
                  AspectRatio(
                    aspectRatio: modelWidth / modelHeight,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.memory(
                          result.image,
                          fit: BoxFit.fill,
                          semanticLabel: 'Image resized for the model',
                        ),
                        ExcludeSemantics(
                          child: Opacity(
                            opacity: _opacity,
                            child: Image.memory(
                              result.overlay,
                              fit: BoxFit.fill,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Text(
                    'The analyzed image is resized to 1024 by 512 pixels. Shapes may look stretched.',
                  ),
                  const Text('Prediction overlay'),
                  Slider(
                    value: _opacity,
                    label: '${(_opacity * 100).round()}%',
                    semanticFormatterCallback: (value) =>
                        '${(value * 100).round()} percent prediction overlay',
                    onChanged: (value) => setState(() => _opacity = value),
                  ),
                  for (final id in result.leadingClasses)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            margin: const EdgeInsets.only(top: 3, right: 8),
                            color: Color(classColors[id]),
                          ),
                          Expanded(
                            child: Text(
                              '${classNames[id]}: ${(result.counts[id] * 100 / result.mask.length).toStringAsFixed(1)}% of image',
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Text(
                    'Percentages show image area, not confidence or accuracy.',
                  ),
                ],
              ),
            ),
          const ExpansionTile(
            title: Text('Model & limitations'),
            tilePadding: EdgeInsets.zero,
            children: [
              Text(
                'Epoch 16 · Seven active categories. Stairs, Crosswalk and Uneven Pavement are inactive.',
              ),
              SizedBox(height: 12),
              Text(
                'Images cannot provide ToF distance readings. Live walking guidance and sensor integration are pending.',
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
