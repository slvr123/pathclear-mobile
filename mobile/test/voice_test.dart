import 'package:flutter_test/flutter_test.dart';
import 'package:pathclear/controllers/voice_controller.dart';
import 'package:pathclear/model/voice_command.dart';
import 'fakes.dart';

void main() {
  test('commands require a complete recognized phrase', () {
    expect(
      parseVoiceCommand('Please connect ESP32.'),
      VoiceCommand.connectEsp32,
    );
    expect(parseVoiceCommand('start analysis'), VoiceCommand.startAnalysis);
    expect(parseVoiceCommand("do not start analysis"), isNull);
    expect(parseVoiceCommand('start analysis and go home'), isNull);
  });
  test(
    'partial, duplicate and canceled recognizer results never repeat actions',
    () async {
      final input = FakeVoiceInput();
      final actions = <VoiceCommand>[];
      var active = false, stoppedOutput = false;
      final voice = VoiceController(
        input: input,
        beforeListen: () async {
          stoppedOutput = true;
        },
        execute: (command) async => actions.add(command),
        onActiveChanged: (value) => active = value,
      );
      await voice.start();
      expect(stoppedOutput, true);
      expect(active, true);
      input.result!('connect camera', false);
      expect(actions, isEmpty);
      input.result!('connect camera', true);
      input.result!('connect camera', true);
      await Future<void>.delayed(Duration.zero);
      expect(actions, [VoiceCommand.connectEsp32]);
      expect(active, false);
      await voice.start();
      final lateResult = input.result!;
      await voice.cancel();
      lateResult('start analysis', true);
      await Future<void>.delayed(Duration.zero);
      expect(actions.length, 1);
      voice.dispose();
    },
  );
  test(
    'recognizer unavailable or denied releases microphone state for retry',
    () async {
      final input = FakeVoiceInput()..available = false;
      final voice = VoiceController(
        input: input,
        beforeListen: () async {},
        execute: (_) async {},
        onActiveChanged: (_) {},
      );
      await voice.start();
      expect(voice.active, false);
      expect(voice.message, contains('unavailable'));
      input.available = true;
      await voice.start();
      input.error!('error_permission');
      await Future<void>.delayed(Duration.zero);
      expect(voice.active, false);
      expect(voice.message, contains('microphone'));
      voice.dispose();
    },
  );
}
