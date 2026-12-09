import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pathclear/model/segmentation.dart';

void main() {
  test('resize preserves fractional half-pixel samples', () {
    final image = img.Image(width: 2, height: 1);
    image.setPixelRgb(0, 0, 0, 20, 40);
    image.setPixelRgb(1, 0, 101, 120, 140);
    final input = prepareRgb(image, width: 3, height: 1);
    expect(input[3], closeTo(50.5 / 255, 1e-7));
    expect(input[0], 0);
    expect(input[6], closeTo(101 / 255, 1e-7));
  });
  test('full reference preprocessing matches exported TensorFlow input', () {
    final image = img.decodePng(
      File('assets/reference/source_rgb.png').readAsBytesSync(),
    )!;
    final actual = prepareRgb(image);
    final expected = ByteData.sublistView(
      File('assets/reference/input_rgb_float32_le.bin').readAsBytesSync(),
    );
    var maxError = 0.0;
    for (var i = 0; i < actual.length; i++) {
      final error = (actual[i] - expected.getFloat32(i * 4, Endian.little))
          .abs();
      if (error > maxError) {
        maxError = error;
      }
    }
    expect(maxError, lessThan(1e-6));
  });
  test('argmax excludes reserved outputs and rejects changed interface', () {
    final logits = Float32List.fromList([
      0,
      1,
      5,
      3,
      0,
      0,
      0,
      -1e9,
      -1e9,
      -1e9,
    ]);
    expect(decodeLogits(logits, pixels: 1).mask.single, 2);
    logits[7] = 10;
    expect(() => decodeLogits(logits, pixels: 1), throwsFormatException);
    logits[7] = -1e9;
    logits[0] = double.nan;
    expect(() => decodeLogits(logits, pixels: 1), throwsFormatException);
  });
}
