import 'dart:typed_data';
import '../model/segmentation.dart';

abstract interface class SegmentationEngine {
  Future<void> initialize();
  Future<Analysis> analyze(Uint8List imageBytes);
  Future<Analysis> verifyReference();
  void dispose();
}
