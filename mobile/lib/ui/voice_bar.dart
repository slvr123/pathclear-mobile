import 'package:flutter/material.dart';
import '../controllers/app_controller.dart';
import '../controllers/voice_controller.dart';
import '../model/voice_command.dart';

class VoiceBar extends StatelessWidget {
  const VoiceBar({super.key, required this.voice, required this.app});
  final VoiceController voice;
  final AppController app;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: voice,
    builder: (context, _) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: voice.active ? voice.cancel : voice.start,
                  icon: Icon(voice.active ? Icons.mic_off : Icons.mic),
                  label: Text(
                    voice.listening
                        ? 'Stop listening'
                        : voice.active
                        ? 'Cancel command'
                        : 'Voice command',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Voice command help',
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Voice commands',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(voiceHelp),
                          TextButton(
                            onPressed: () => app.feedback(voiceHelp),
                            child: const Text('Read help aloud'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                icon: const Icon(Icons.help_outline),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Semantics(
            liveRegion: !app.talkBackActive,
            child: Text(
              voice.message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    ),
  );
}
