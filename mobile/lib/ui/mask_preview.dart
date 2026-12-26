import 'package:flutter/material.dart';
import '../model/segmentation.dart';

/// Keeps the color key with its frame, clear of the pixels being inspected.
class MaskPreview extends StatelessWidget {
  const MaskPreview({super.key, required this.result, required this.child});

  MaskPreview.overlay({
    super.key,
    required this.result,
    required double opacity,
  }) : child = Center(
         heightFactor: 1,
         child: ClipRRect(
           borderRadius: BorderRadius.circular(12),
           child: AspectRatio(
             aspectRatio: result.width / result.height,
             child: Stack(
               fit: StackFit.expand,
               children: [
                 Image.memory(
                   result.image,
                   fit: BoxFit.fill,
                   gaplessPlayback: true,
                   semanticLabel: 'Image resized for the model',
                 ),
                 ExcludeSemantics(
                   child: Opacity(
                     opacity: opacity,
                     child: Image.memory(
                       result.overlay,
                       fit: BoxFit.fill,
                       gaplessPlayback: true,
                     ),
                   ),
                 ),
               ],
             ),
           ),
         ),
       );

  final Analysis result;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final sideBySide =
            screen.width > screen.height && constraints.maxWidth >= 480;
        final preview = ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: (screen.height * (sideBySide ? .42 : .35)).clamp(
              120.0,
              400.0,
            ),
          ),
          child: child,
        );
        final legend = MaskLegend(result);
        if (sideBySide) {
          return Row(
            children: [
              Expanded(child: preview),
              const SizedBox(width: 16),
              SizedBox(width: 272, child: legend),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [preview, const SizedBox(height: 12), legend],
        );
      },
    );
  }
}

class MaskLegend extends StatelessWidget {
  const MaskLegend(this.result, {super.key});

  final Analysis result;
  static const _colors = [
    'purple',
    'pink',
    'red',
    'blue',
    'brown',
    'orange',
    'green',
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Keep colors in model order even as the relative areas change on video.
    final ids = result.leadingClasses..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Mask colors · image area',
          style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 8.0;
            final minWidth = MediaQuery.textScalerOf(context).scale(14) * 9;
            final columns = ((constraints.maxWidth + gap) / (minWidth + gap))
                .floor()
                .clamp(1, 3);
            final width = (constraints.maxWidth + gap) / columns - gap;
            return Wrap(
              spacing: gap,
              runSpacing: 8,
              children: [
                for (final id in ids)
                  Semantics(
                    container: true,
                    excludeSemantics: true,
                    label:
                        '${classNames[id]}, ${_colors[id]}, ${_percent(id).replaceFirst('<', 'less than ')} of the image',
                    child: SizedBox(
                      width: width,
                      child: Row(
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: Color(classColors[id]),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: scheme.outline),
                            ),
                            child: const SizedBox.square(dimension: 16),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${classNames[id]} ${_percent(id)}',
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.25,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  String _percent(int id) {
    final percent = result.counts[id] * 100 / result.mask.length;
    return percent < .1 ? '<0.1%' : '${percent.toStringAsFixed(1)}%';
  }
}
