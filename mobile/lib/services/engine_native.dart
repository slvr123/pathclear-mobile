import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import '../model/segmentation.dart';
import 'engine_contract.dart';

SegmentationEngine createEngine() => NativeEngine();
FrameEngine createFrameEngine() => NativeEngine();

/// One interpreter in one worker. Frames are serialized by the controller;
/// neither the 20 MiB logits nor image decoding block the UI isolate.
class NativeEngine implements SegmentationEngine, FrameEngine {
  Isolate? _isolate;
  ReceivePort? _events;
  SendPort? _commands;
  Future<void>? _initializing;
  final Map<int, Completer<Analysis>> _pending = {};
  var _nextId = 0;
  bool _disposed = false;

  @override
  Future<void> initialize() => _initializing ??= _start();

  Future<void> _start() async {
    final model = await rootBundle.load(
      'assets/model/pathclear_epoch16_float32.tflite',
    );
    final modelBytes = model.buffer.asUint8List(
      model.offsetInBytes,
      model.lengthInBytes,
    );
    if (sha256.convert(modelBytes).toString() !=
        '7da27f10d6d3c3909826860cae1fac93d8c6007656b10bf1f0ba5ba3bc595d48') {
      throw StateError('Model integrity check failed.');
    }
    if (_disposed) {
      throw StateError('Model service closed.');
    }
    final ready = Completer<void>();
    _events = ReceivePort();
    _events!.listen((dynamic event) {
      if (event is SendPort) {
        _commands = event;
        if (!ready.isCompleted) {
          ready.complete();
        }
      } else if (event is Map) {
        final completer = _pending.remove(event['id']);
        if (event['error'] != null) {
          final error = StateError(event['error'] as String);
          if (!ready.isCompleted) {
            ready.completeError(error);
          }
          completer?.completeError(error);
        } else {
          completer?.complete(event['result'] as Analysis);
        }
      } else if (event == null || event is List) {
        final error = StateError(
          'The model worker stopped. Reopen the app to retry.',
        );
        if (!ready.isCompleted) {
          ready.completeError(error);
        }
        for (final pending in _pending.values) {
          pending.completeError(error);
        }
        _pending.clear();
        _commands = null;
      }
    });
    _isolate = await Isolate.spawn(
      _worker,
      (_events!.sendPort, modelBytes),
      onError: _events!.sendPort,
      onExit: _events!.sendPort,
    );
    try {
      await ready.future.timeout(const Duration(seconds: 30));
    } catch (_) {
      dispose();
      rethrow;
    }
  }

  Future<Analysis> _request(
    String kind,
    Uint8List data, {
    Uint8List? expected,
    int? turns,
  }) async {
    await initialize();
    if (_disposed || _commands == null) {
      throw StateError('Model service is unavailable.');
    }
    if (_pending.isNotEmpty) {
      throw StateError('A frame is already being analyzed.');
    }
    final id = _nextId++;
    final result = Completer<Analysis>();
    _pending[id] = result;
    _commands!.send({
      'id': id,
      'kind': kind,
      'data': TransferableTypedData.fromList([data]),
      'expected': expected,
      'turns': turns,
    });
    try {
      return await result.future.timeout(const Duration(seconds: 90));
    } on TimeoutException {
      dispose();
      throw StateError('Analysis timed out. Reopen the app to retry.');
    } finally {
      _pending.remove(id);
    }
  }

  @override
  Future<Analysis> analyze(Uint8List imageBytes) =>
      _request('image', imageBytes);

  @override
  Future<Analysis> analyzeFrame(Uint8List bytes, int quarterTurns) =>
      _request('frame', bytes, turns: quarterTurns);

  @override
  Future<Analysis> verifyReference() async {
    final input = await rootBundle.load(
      'assets/reference/input_rgb_float32_le.bin',
    );
    final expectedPng = await rootBundle.load(
      'assets/reference/expected_tflite_ids.png',
    );
    return _request(
      'reference',
      input.buffer.asUint8List(input.offsetInBytes, input.lengthInBytes),
      expected: expectedPng.buffer.asUint8List(
        expectedPng.offsetInBytes,
        expectedPng.lengthInBytes,
      ),
    );
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _commands?.send({'kind': 'close'});
    // The worker may be inside a synchronous native invoke, so ensure exit.
    _isolate?.kill(priority: Isolate.beforeNextEvent);
    _events?.close();
    for (final p in _pending.values) {
      p.completeError(StateError('Model service closed.'));
    }
    _pending.clear();
  }
}

void _worker((SendPort, Uint8List) start) {
  final (reply, bytes) = start;
  Interpreter? interpreter;
  final commands = ReceivePort();
  try {
    final options = InterpreterOptions()..threads = 2;
    interpreter = Interpreter.fromBuffer(bytes, options: options);
    options.delete();
    interpreter.allocateTensors();
    if (interpreter.getInputTensor(0).shape.join(',') != '1,512,1024,3' ||
        interpreter.getOutputTensor(0).shape.join(',') != '1,512,1024,10') {
      throw StateError('Model interface mismatch.');
    }
    reply.send(commands.sendPort);
  } catch (error) {
    interpreter?.close();
    commands.close();
    reply.send({'error': '$error'});
    return;
  }
  final model = interpreter;
  commands.listen((dynamic message) {
    if (message['kind'] == 'close') {
      model.close();
      commands.close();
      return;
    }
    try {
      final data = (message['data'] as TransferableTypedData)
          .materialize()
          .asUint8List();
      late Float32List input;
      FrameFit? frame;
      Uint8List? expected;
      if (message['kind'] == 'reference') {
        if (data.lengthInBytes != modelWidth * modelHeight * 3 * 4) {
          throw const FormatException('Reference input is truncated.');
        }
        input = Float32List(modelWidth * modelHeight * 3);
        final reader = ByteData.sublistView(data);
        for (var i = 0; i < input.length; i++) {
          input[i] = reader.getFloat32(i * 4, Endian.little);
        }
        final expectedImage = img.decodePng(message['expected'] as Uint8List)!;
        expected = Uint8List.fromList([
          for (final pixel in expectedImage) pixel.r.toInt(),
        ]);
      } else {
        if (data.length > 20 * 1024 * 1024) {
          throw const FormatException('Choose an image smaller than 20 MB.');
        }
        final decoder = img.findDecoderForData(data);
        final info = decoder?.startDecode(data);
        if (info == null || info.width * info.height > 24000000) {
          throw const FormatException(
            'Choose a supported image up to 24 megapixels.',
          );
        }
        final image = decoder!.decodeFrame(0);
        if (image == null) {
          throw const FormatException('This image could not be decoded.');
        }
        final source = img.bakeOrientation(image);
        if (message['turns'] case final int turns) {
          final prepared = prepareFrame(source, turns);
          input = prepared.input;
          frame = prepared.fit;
        } else {
          input = prepareRgb(source);
        }
      }
      final timer = Stopwatch()..start();
      model.getInputTensor(0).data = input.buffer.asUint8List();
      model.invoke();
      final elapsed = timer.elapsedMilliseconds;
      final output = model.getOutputTensor(0).data;
      final logits = Float32List.view(
        output.buffer,
        output.offsetInBytes,
        output.lengthInBytes ~/ 4,
      );
      final result = renderAnalysis(
        input,
        logits,
        elapsed,
        expectedMask: expected,
        frame: frame,
      );
      if (result.agreement != null && result.agreement! < .999) {
        throw StateError(
          'Reference check failed: ${(result.agreement! * 100).toStringAsFixed(3)}% agreement.',
        );
      }
      reply.send({'id': message['id'], 'result': result});
    } catch (error) {
      reply.send({'id': message['id'], 'error': '$error'});
    }
  });
}
