import 'dart:typed_data';
import '../model/segmentation.dart';

abstract interface class FrameEngine {
  Future<Analysis> analyzeFrame(Uint8List bytes, int quarterTurns);
  void dispose();
}

abstract interface class SegmentationEngine {
  Future<void> initialize();
  Future<Analysis> analyze(Uint8List imageBytes);
  Future<Analysis> verifyReference();
  void dispose();
}
