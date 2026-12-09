import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:pathclear/model/segmentation.dart';
import 'package:pathclear/services/engine_contract.dart';
import 'package:pathclear/ui/image_model_test_page.dart';

class TestEngine implements SegmentationEngine {
  Uint8List? received;
  bool disposed = false;
  Completer<Analysis>? pending;
  @override
  Future<void> initialize() async {}
  @override
  Future<Analysis> analyze(Uint8List imageBytes) async {
    received = imageBytes;
    if (pending != null) return pending!.future;
    final png = img.encodePng(img.Image(width: 2, height: 1));
    return Analysis(
      image: png,
      overlay: png,
      mask: Uint8List(2),
      counts: [2, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      inferenceMs: 123,
    );
  }

  @override
  Future<Analysis> verifyReference() => throw UnimplementedError();
  @override
  void dispose() {
    disposed = true;
  }
}

void main() {
  testWidgets(
    'selected photo reaches model and displays area, then releases model',
    (tester) async {
      final engine = TestEngine();
      final bytes = Uint8List.fromList([1, 2, 3]);
      await tester.pumpWidget(
        MaterialApp(
          home: ImageModelTestPage(
            engineFactory: () => engine,
            pickImage: () async => XFile.fromData(bytes, name: 'photo.png'),
          ),
        ),
      );
      await tester.tap(find.text('Choose an image'));
      await tester.pumpAndSettle();
      expect(engine.received, bytes);
      await tester.scrollUntilVisible(find.text('Road: 100.0% of image'), 250);
      expect(find.text('Result: Selected photo'), findsOneWidget);
      expect(find.text('123 ms model inference'), findsOneWidget);
      expect(
        find.text('Percentages show image area, not confidence or accuracy.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      expect(engine.disposed, true);
    },
  );

  testWidgets('cancel never loads model and oversized image explains retry', (
    tester,
  ) async {
    var attempts = 0, creations = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ImageModelTestPage(
          engineFactory: () {
            creations++;
            return TestEngine();
          },
          pickImage: () async => attempts++ == 0
              ? null
              : XFile.fromData(Uint8List(20 * 1024 * 1024 + 1)),
        ),
      ),
    );
    await tester.tap(find.text('Choose an image'));
    await tester.pumpAndSettle();
    expect(creations, 0);
    await tester.tap(find.text('Choose an image'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Choose an image smaller than 20 MB.'),
      findsOneWidget,
    );
    expect(creations, 0);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets(
    'leaving during analysis disposes engine and ignores late failure',
    (tester) async {
      final engine = TestEngine()..pending = Completer<Analysis>();
      await tester.pumpWidget(
        MaterialApp(
          home: ImageModelTestPage(
            engineFactory: () => engine,
            pickImage: () async => XFile.fromData(Uint8List(1)),
          ),
        ),
      );
      await tester.tap(find.text('Choose an image'));
      await tester.pump();
      expect(engine.received, isNotNull);
      await tester.pumpWidget(const SizedBox());
      engine.pending!.completeError(StateError('Worker closed'));
      await tester.pump();
      expect(engine.disposed, true);
      expect(tester.takeException(), isNull);
    },
  );
}
