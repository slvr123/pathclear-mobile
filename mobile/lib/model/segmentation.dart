import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

const modelWidth = 1024;
const modelHeight = 512;
const classNames = [
  'Road',
  'Sidewalk',
  'Person',
  'Vehicle',
  'Boundary',
  'Obstacle',
  'Vegetation',
  'Stairs',
  'Crosswalk',
  'Uneven Pavement',
];
const classColors = [
  0xff804080,
  0xfff423e8,
  0xffdc143c,
  0xff005adc,
  0xff826e50,
  0xffffaa00,
  0xff419b3c,
  0xff00cdcd,
  0xffffff64,
  0xffb45f14,
];

class Analysis {
  const Analysis({
    required this.image,
    required this.overlay,
    required this.mask,
    required this.counts,
    required this.inferenceMs,
    this.blended,
    this.width = modelWidth,
    this.height = modelHeight,
    this.agreement,
  });
  final Uint8List image;
  final Uint8List overlay;

  /// Precomposed in the worker so image decoding cannot mix two frames.
  final Uint8List? blended;
  final int width, height;
  final Uint8List mask;
  final List<int> counts;
  final int inferenceMs;
  final double? agreement;
  List<int> get leadingClasses => [
    for (var i = 0; i < 7; i++)
      if (counts[i] > 0) i,
  ]..sort((a, b) => counts[b].compareTo(counts[a]));
  String get spokenSummary =>
      'Image contains ${leadingClasses.take(3).map((i) => classNames[i].toLowerCase()).join(', ')}.';
}

/// TensorFlow half-pixel bilinear RGB resize, preserving fractional values.
/// It deliberately does not use image.copyResize's different sample convention.
Float32List prepareRgb(
  img.Image image, {
  int width = modelWidth,
  int height = modelHeight,
}) {
  final output = Float32List(width * height * 3);
  for (var y = 0; y < height; y++) {
    final sy = ((y + .5) * image.height / height - .5).clamp(
      0.0,
      image.height - 1.0,
    );
    final y0 = sy.floor(), y1 = math.min(y0 + 1, image.height - 1);
    final fy = sy - y0;
    for (var x = 0; x < width; x++) {
      final sx = ((x + .5) * image.width / width - .5).clamp(
        0.0,
        image.width - 1.0,
      );
      final x0 = sx.floor(), x1 = math.min(x0 + 1, image.width - 1);
      final fx = sx - x0;
      final a = image.getPixel(x0, y0), b = image.getPixel(x1, y0);
      final c = image.getPixel(x0, y1), d = image.getPixel(x1, y1);
      for (var channel = 0; channel < 3; channel++) {
        final top = a[channel] + (b[channel] - a[channel]) * fx;
        final bottom = c[channel] + (d[channel] - c[channel]) * fx;
        output[(y * width + x) * 3 + channel] =
            (top + (bottom - top) * fy) / 255.0;
      }
    }
  }
  return output;
}

/// The active rectangle is shared by preprocessing and all output layers.
class FrameFit {
  const FrameFit(this.width, this.height);
  final int width, height;
  int get left => (modelWidth - width) ~/ 2;
  int get top => (modelHeight - height) ~/ 2;
  int index(int x, int y) => (y + top) * modelWidth + left + x;
}

({Float32List input, FrameFit fit}) prepareFrame(img.Image source, int turns) {
  final upright = turns == 0
      ? source
      : img.copyRotate(source, angle: 90 * turns);
  final scale = math.min(
    modelWidth / upright.width,
    modelHeight / upright.height,
  );
  final fit = FrameFit(
    math.max(1, (upright.width * scale).round()),
    math.max(1, (upright.height * scale).round()),
  );
  final rgb = prepareRgb(upright, width: fit.width, height: fit.height);
  if (fit.width == modelWidth && fit.height == modelHeight) {
    return (input: rgb, fit: fit);
  }
  final padded = Float32List(modelWidth * modelHeight * 3);
  final row = fit.width * 3;
  for (var y = 0; y < fit.height; y++) {
    final start = fit.index(0, y) * 3;
    padded.setRange(start, start + row, rgb, y * row);
  }
  return (input: padded, fit: fit);
}

({Uint8List mask, List<int> counts}) decodeLogits(
  Float32List logits, {
  int pixels = modelWidth * modelHeight,
}) {
  if (logits.length != pixels * 10) {
    throw const FormatException('Unexpected model output size.');
  }
  final mask = Uint8List(pixels), counts = List.filled(10, 0);
  for (var p = 0; p < pixels; p++) {
    var best = 0;
    for (var label = 0; label < 10; label++) {
      final value = logits[p * 10 + label];
      if (!value.isFinite) {
        throw const FormatException('The model returned invalid values.');
      }
      if (label >= 7 && value != -1e9) {
        throw const FormatException('Reserved class gate changed.');
      }
      if (value > logits[p * 10 + best]) {
        best = label;
      }
    }
    if (best >= 7) {
      throw const FormatException('An untrained class was predicted.');
    }
    mask[p] = best;
    counts[best]++;
  }
  return (mask: mask, counts: counts);
}

Analysis renderAnalysis(
  Float32List input,
  Float32List logits,
  int elapsed, {
  Uint8List? expectedMask,
  FrameFit? frame,
}) {
  final decoded = decodeLogits(logits);
  final area = frame ?? const FrameFit(modelWidth, modelHeight);
  final pixels = area.width * area.height;
  final rgb = Uint8List(pixels * 3);
  final overlay = Uint8List(pixels * 3);
  final blended = frame == null ? null : Uint8List(pixels * 3);
  final mask = Uint8List(pixels);
  final counts = List.filled(classNames.length, 0);
  var matching = 0;
  for (var i = 0; i < pixels; i++) {
    final p = area.index(i % area.width, i ~/ area.width);
    final label = mask[i] = decoded.mask[p];
    counts[label]++;
    final color = classColors[label];
    for (var channel = 0; channel < 3; channel++) {
      final j = i * 3 + channel;
      rgb[j] = (input[p * 3 + channel] * 255).round().clamp(0, 255);
      overlay[j] = (color >> (16 - channel * 8)) & 255;
      if (blended != null) {
        blended[j] = (rgb[j] * 55 + overlay[j] * 45) ~/ 100;
      }
    }
    if (expectedMask != null && mask[i] == expectedMask[i]) {
      matching++;
    }
  }
  Uint8List png(Uint8List data) => img.encodePng(
    img.Image.fromBytes(
      width: area.width,
      height: area.height,
      bytes: data.buffer,
      numChannels: 3,
    ),
    level: 1,
  );
  return Analysis(
    image: png(rgb),
    overlay: png(overlay),
    blended: blended == null ? null : png(blended),
    width: area.width,
    height: area.height,
    mask: mask,
    counts: counts,
    inferenceMs: elapsed,
    agreement: expectedMask == null ? null : matching / pixels,
  );
}
