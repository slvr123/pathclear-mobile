# PathClear documentation

Domain terms are defined in [CONTEXT.md](../CONTEXT.md). Setup and run commands are in the [root README](../README.md).

## design/: the target system (from the thesis manuscript)

Derived from *PathClear*, Chapters 1–3 (CS 307 Thesis 1, November 2026). The manuscript is not committed to the repo. Its literature review, questionnaires, work plan and commercialisation chapters are left out here.

| File | Covers |
| --- | --- |
| [overview.md](design/overview.md) | Problem, objectives, scope, what PathClear does not do, delimitations |
| [architecture.md](design/architecture.md) | Three tiers on two devices, links, data and privacy |
| [operating-modes.md](design/operating-modes.md) | Phone-connected and standalone modes, capability tiers, switching rules |
| [perception.md](design/perception.md) | PathClear Class Set, FOMO classes, training data |
| [fusion-and-alerts.md](design/fusion-and-alerts.md) | Fusion, alert issuance rules, latency budget |
| [hardware.md](design/hardware.md) | Components, NoIR caveat, power |
| [model-selection.md](design/model-selection.md) | Constraints, selected models, measured results |
| [testing.md](design/testing.md) | Test cases, model validation, usability evaluation, operating procedure |

## adr/: key decisions

- [0001: Dual-mode operation with standalone fallback](adr/0001-dual-mode-with-standalone-fallback.md)
- [0002: Fast-SCNN on the phone, FOMO in both modes](adr/0002-fast-scnn-plus-fomo-in-both-modes.md)
- [0003: Phrase IDs over BLE to clips stored on the glasses](adr/0003-phrase-ids-over-ble.md)

## app/: the companion app as built (current)

- [companion-foundation.md](app/companion-foundation.md): architecture, contracts, modes, preferences, verification, known limits
- [companion-ui-direction.md](app/companion-ui-direction.md): interface direction, phone-camera testing, hotspot setup

## history/: superseded build notes

These are kept unedited for the record. They describe the earlier camera experiment (`mobile/lib/experimental_main.dart`), not the current companion app.

- [android-handoff.md](history/android-handoff.md): the original Flutter decision and the **epoch-16 model contract** (still accurate)
- [android-verification.md](history/android-verification.md): verification logs for builds 1–3
- [voice-and-stream.md](history/voice-and-stream.md): build 2, voice commands and ESP32 streaming
- [eyewear-build3.md](history/eyewear-build3.md): build 3, eyewear workflow and temple audio
- [experimental-android.md](history/experimental-android.md): the previous root README

## Design vs current app

The manuscript describes the target system, and the app is a companion demo on the way to it. Known gaps:

| Area | Design (manuscript) | Current app |
| --- | --- | --- |
| Mode selection | Automatic: phone-connected mode when both links are up, standalone mode otherwise | The **Automatic** preference matches this; **Full Perception** and **Standalone Perception** can also be chosen manually |
| Minimum Android | Android 14+ with hardware acceleration | `minSdk = 24` (Android 7.0) |
| Speech output | Pre-recorded clips on the glasses (MAX98357A), triggered by phrase IDs over BLE | Android TTS through a paired Bluetooth audio device |
| Glasses ↔ phone link | Direct Wi-Fi for frames plus BLE for ToF, phrase IDs and threshold | ESP32 HTTP/MJPEG over a phone hotspot (experiment); BLE not implemented; device sync is simulated |
| Segmentation | 10 classes, fine-tuned on Philippine NoIR data | Epoch-16 Cityscapes adaptation with 7 of 10 classes active, used only in the image and phone-camera test tools |
| Object detection | FOMO v2 on the phone and the glasses | Not implemented |
| ToF ranging and fusion | VL53L1X fused with FOMO and Fast-SCNN | Not integrated; live guidance uses scripted demo events |
| Alert rules | Issued on entering a hazard state, suppression interval, corridor only, adjustable threshold | Guidance engine filters scripted events by user preferences |
