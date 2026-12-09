import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pathclear/services/engine_native.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android native model and photo path match the reference mask', (
    tester,
  ) async {
    final engine = NativeEngine();
    try {
      final reference = await engine.verifyReference();
      expect(reference.agreement, greaterThanOrEqualTo(.999));
      final asset = await rootBundle.load('assets/reference/source_rgb.png');
      final photo = await engine.analyze(
        asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes),
      );
      var same = 0;
      for (var i = 0; i < photo.mask.length; i++) {
        if (photo.mask[i] == reference.mask[i]) {
          same++;
        }
      }
      expect(same / photo.mask.length, greaterThanOrEqualTo(.999));
      // Emulator timing is diagnostic, not phone performance.
      // ignore: avoid_print
      print(
        'REFERENCE_AGREEMENT=${reference.agreement}; PHOTO_AGREEMENT=${same / photo.mask.length}; INFERENCE_MS=${photo.inferenceMs}',
      );
    } finally {
      engine.dispose();
    }
  });
}
