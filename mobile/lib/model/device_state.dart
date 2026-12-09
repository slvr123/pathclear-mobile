enum ProcessingMode {
  automatic('Automatic', 'Recommended. Phone first, glasses as fallback.'),
  full('Full Perception', 'Phone processing only. Requires a connection.'),
  standalone(
    'Standalone Perception',
    'Glasses processing only. Planned for basic alerts.',
  );

  const ProcessingMode(this.label, this.description);
  final String label, description;
}

enum PerceptionMode {
  full('Full Perception'),
  standalone('Standalone Perception');

  const PerceptionMode(this.label);
  final String label;
}

class PathClearDeviceState {
  const PathClearDeviceState({
    this.connected = false,
    this.currentMode,
    this.batteryLevel,
    this.cameraReady = false,
    this.tofReady = false,
    this.standaloneAIReady = false,
    this.phoneModelReady = false,
    this.lastSync,
  });
  final bool connected;
  final PerceptionMode? currentMode;
  final int? batteryLevel;
  final bool cameraReady, tofReady, standaloneAIReady, phoneModelReady;
  final DateTime? lastSync;

  PerceptionMode? resolve(ProcessingMode preference) {
    if (!connected || !cameraReady || !tofReady) return null;
    return switch (preference) {
      ProcessingMode.full => phoneModelReady ? PerceptionMode.full : null,
      ProcessingMode.standalone =>
        standaloneAIReady ? PerceptionMode.standalone : null,
      ProcessingMode.automatic =>
        phoneModelReady
            ? PerceptionMode.full
            : standaloneAIReady
            ? PerceptionMode.standalone
            : null,
    };
  }

  PathClearDeviceState withMode(PerceptionMode? mode) => PathClearDeviceState(
    connected: connected,
    currentMode: mode,
    batteryLevel: batteryLevel,
    cameraReady: cameraReady,
    tofReady: tofReady,
    standaloneAIReady: standaloneAIReady,
    phoneModelReady: phoneModelReady,
    lastSync: lastSync,
  );

  PathClearDeviceState withSync(DateTime? time) => PathClearDeviceState(
    connected: connected,
    currentMode: currentMode,
    batteryLevel: batteryLevel,
    cameraReady: cameraReady,
    tofReady: tofReady,
    standaloneAIReady: standaloneAIReady,
    phoneModelReady: phoneModelReady,
    lastSync: time,
  );
}
