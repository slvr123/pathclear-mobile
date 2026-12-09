# Alerts are phrase IDs sent over BLE to clips stored on the glasses

In phone-connected mode, the phone sends a **phrase identifier** over BLE, and the glasses play the matching pre-recorded clip from flash through their own speaker (MAX98357A). The phone does not synthesize speech or stream audio.

The reasons:

- The payload is tiny, so it does not compete with the Wi-Fi image stream.
- BLE costs far less power than a second high-rate channel.
- Standalone mode plays the same clips, so an alert is worded identically whichever device issued it.

The cost is that the vocabulary is fixed: a new phrase means re-flashing the glasses.

## Consequences

The current companion app does not follow this yet. It speaks with Android TTS through a separate Bluetooth audio device. See the gap table in [docs/README.md](../README.md).
