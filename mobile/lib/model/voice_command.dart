enum VoiceCommand {
  home,
  camera,
  profile,
  activity,
  connectEsp32,
  connectPhone,
  disconnect,
  pause,
  analyze,
  startAnalysis,
  readResult,
  connectionStatus,
  checkModel,
  enableFeedback,
  mute,
  help,
}

VoiceCommand? parseVoiceCommand(String transcript) {
  final text = transcript
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceFirst(RegExp(r'^(hey pathclear |pathclear |please )'), '');
  return const <String, VoiceCommand>{
    'home': VoiceCommand.home,
    'go home': VoiceCommand.home,
    'open camera': VoiceCommand.camera,
    'camera': VoiceCommand.camera,
    'device': VoiceCommand.camera,
    'settings': VoiceCommand.profile,
    'open settings': VoiceCommand.profile,
    'profile': VoiceCommand.profile,
    'activity': VoiceCommand.activity,
    'open activity': VoiceCommand.activity,
    'connect camera': VoiceCommand.connectEsp32,
    'connect eyewear': VoiceCommand.connectEsp32,
    'connect esp32': VoiceCommand.connectEsp32,
    'connect esp 32': VoiceCommand.connectEsp32,
    'start camera': VoiceCommand.connectEsp32,
    'use phone camera': VoiceCommand.connectPhone,
    'start phone camera': VoiceCommand.connectPhone,
    'stop': VoiceCommand.disconnect,
    'stop camera': VoiceCommand.disconnect,
    'disconnect camera': VoiceCommand.disconnect,
    'stop analysis': VoiceCommand.disconnect,
    'pause': VoiceCommand.pause,
    'pause analysis': VoiceCommand.pause,
    'analyze': VoiceCommand.analyze,
    'analyse': VoiceCommand.analyze,
    'analyze frame': VoiceCommand.analyze,
    'scan': VoiceCommand.analyze,
    'start pathclear': VoiceCommand.startAnalysis,
    'start path clear': VoiceCommand.startAnalysis,
    'start analysis': VoiceCommand.startAnalysis,
    'start scanning': VoiceCommand.startAnalysis,
    'resume': VoiceCommand.startAnalysis,
    'repeat': VoiceCommand.readResult,
    'repeat last result': VoiceCommand.readResult,
    'read result': VoiceCommand.readResult,
    'describe scene': VoiceCommand.readResult,
    'describe the scene': VoiceCommand.readResult,
    'what do you see': VoiceCommand.readResult,
    'connection status': VoiceCommand.connectionStatus,
    'status': VoiceCommand.connectionStatus,
    'check model': VoiceCommand.checkModel,
    'run model check': VoiceCommand.checkModel,
    'enable voice feedback': VoiceCommand.enableFeedback,
    'voice on': VoiceCommand.enableFeedback,
    'unmute': VoiceCommand.enableFeedback,
    'mute': VoiceCommand.mute,
    'voice off': VoiceCommand.mute,
    'stop speaking': VoiceCommand.mute,
    'help': VoiceCommand.help,
    'voice help': VoiceCommand.help,
  }[text];
}

const voiceHelp =
    'Tap Voice command before each command. Say start PathClear, pause, resume, repeat, connection status, describe the scene, mute, voice on, or help. Start PathClear requires a camera address and a completed audio check. Repeat reads the latest result with its age. The microphone turns off after each command. A wake phrase and eyewear button are not configured.';
