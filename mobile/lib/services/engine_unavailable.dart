import 'dart:typed_data';
import '../model/segmentation.dart';
import 'engine_contract.dart';

SegmentationEngine createEngine() => _Unavailable();

class _Unavailable implements SegmentationEngine {
  @override
  Future<void> initialize() async => throw UnsupportedError(
    'Model inference runs in the Android app. This browser is a UI preview.',
  );
  @override
  Future<Analysis> analyze(Uint8List imageBytes) async =>
      throw UnsupportedError('Open the Android app to analyze images.');
  @override
  Future<Analysis> verifyReference() async =>
      throw UnsupportedError('Open the Android app to run the model check.');
  @override
  void dispose() {}
}
