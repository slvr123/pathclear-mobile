import 'dart:async';
import 'dart:typed_data';
import 'package:pathclear/model/app_data.dart';
import 'package:pathclear/model/segmentation.dart';
import 'package:pathclear/services/engine_contract.dart';
import 'package:pathclear/services/local_store.dart';
import 'package:pathclear/services/speech_service.dart';
import 'package:pathclear/services/voice_input.dart';
import 'package:image/image.dart' as img;
import 'package:pathclear/services/device_platform.dart';

class MemoryStore implements LocalStore {
  AppSettings settings = const AppSettings();
  List<ActivityEntry> activity = [];
  bool failRead = false, failWrite = false;
  int writes = 0;
  @override
  Future<({AppSettings settings, List<ActivityEntry> activity})> read() async {
    if (failRead) {
      throw StateError('unreadable');
    }
    return (settings: settings, activity: activity);
  }

  @override
  Future<void> write(AppSettings value, List<ActivityEntry> entries) async {
    if (failWrite) {
      throw StateError('full');
    }
    settings = value;
    activity = entries;
    writes++;
  }
}

class FakeEngine implements SegmentationEngine {
  Completer<Analysis>? pending;
  int calls = 0;
  @override
  Future<void> initialize() async {}
  @override
  Future<Analysis> analyze(Uint8List bytes) async {
    calls++;
    return pending?.future ??
        Analysis(
          image: img.encodePng(img.Image(width: 2, height: 1)),
          overlay: img.encodePng(img.Image(width: 2, height: 1)),
          mask: Uint8List(1),
          counts: [1, 0, 0, 0, 0, 0, 0, 0, 0, 0],
          inferenceMs: 10,
        );
  }

  @override
  Future<Analysis> verifyReference() => analyze(Uint8List(0));
  @override
  void dispose() {}
}

class FakeSpeech implements SpeechService {
  final List<String> spoken = [];
  int stops = 0;
  @override
  Future<void> speak(String text, {double rate = .45}) async {
    spoken.add(text);
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}

class FakeVoiceInput implements VoiceInput {
  bool available = true;
  int cancels = 0;
  void Function(String, bool)? result;
  void Function(String)? status, error;
  @override
  Future<bool> initialize({
    required void Function(String) onStatus,
    required void Function(String) onError,
  }) async {
    status = onStatus;
    error = onError;
    return available;
  }

  @override
  Future<void> listen(void Function(String, bool) onResult) async {
    result = onResult;
    status?.call('listening');
  }

  @override
  Future<void> cancel() async {
    cancels++;
  }
}

class FakeDevicePlatform implements DevicePlatform {
  final eventController = StreamController<Map<String, dynamic>>.broadcast(
    sync: true,
  );
  bool available = true, phoneOutput = false, active = false;
  String outputId = 'headset-1';
  int starts = 0, stops = 0;
  Completer<void>? pendingStart;
  final List<String> spoken = [];
  @override
  Stream<Map<String, dynamic>> get events => eventController.stream;
  @override
  Future<Map<String, dynamic>> status() async => {
    'available': available,
    'outputId': available ? outputId : '',
    'outputName': available ? 'Test headset' : 'No Bluetooth audio detected',
    'phoneTestOutput': phoneOutput,
    'bluetoothMic': false,
    'talkBack': false,
  };
  @override
  Future<void> openBluetoothSettings() async {}
  @override
  Future<void> setPhoneTestOutput(bool enabled) async {
    phoneOutput = enabled;
    outputId = enabled ? 'phone' : 'headset-1';
  }

  @override
  Future<void> startSession() async {
    starts++;
    await pendingStart?.future;
    active = true;
  }

  @override
  Future<void> stopSession() async {
    stops++;
    active = false;
  }

  @override
  Future<void> heartbeat() async {}
  @override
  Future<void> speak(String text, double rate) async {
    spoken.add(text);
  }

  @override
  Future<void> stopSpeech() async {}
  Future<void> disconnect() async {
    available = false;
    eventController.add(await status());
  }

  Future<void> close() => eventController.close();
}
