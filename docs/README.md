# PathClear documentation

How to run and build the app is in the [repository README](../README.md).
How to wire, flash and test the glasses is in the [firmware README](../firmware/README.md).
Domain terms are defined in [the glossary](glossary.md).

## Target system (`design/`, from the thesis manuscript)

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

## Companion app (`app/`)

| Document | Read it for |
| --- | --- |
| [companion-foundation.md](app/companion-foundation.md) | Architecture, event and device contracts, operating modes, settings sync, and future integration work |
| [companion-ui-direction.md](app/companion-ui-direction.md) | Visual direction, phone-hotspot setup, and the WCAG 2.2 AA design rules and tests |
| [accessibility-checklist.md](app/accessibility-checklist.md) | Blank manual TalkBack and Accessibility Scanner checklist; copy it to run it |
| [verification-log.md](app/verification-log.md) | Dated record of builds, test runs, and manual checks |

## Decisions (`adr/`)

| Document | Decision |
| --- | --- |
| [0001-dual-mode-with-standalone-fallback.md](adr/0001-dual-mode-with-standalone-fallback.md) | Dual-mode operation with standalone fallback |
| [0002-fast-scnn-plus-fomo-in-both-modes.md](adr/0002-fast-scnn-plus-fomo-in-both-modes.md) | Fast-SCNN on the phone, FOMO in both modes |
| [0003-phrase-ids-over-ble.md](adr/0003-phrase-ids-over-ble.md) | Phrase IDs over BLE to clips stored on the glasses |
| [0004-wcag-22-aa-self-assessed-target.md](adr/0004-wcag-22-aa-self-assessed-target.md) | The companion app targets WCAG 2.2 AA plus three AAA criteria, self-assessed |

## Earlier builds (`history/`)

These describe the camera experiment behind `mobile/lib/experimental_main.dart` and the earlier ESP32-CAM firmware. They are kept for the record, not as current instructions.

| Document | Build |
| --- | --- |
| [android-baseline-handoff.md](history/android-baseline-handoff.md) | First Android baseline: model contract and frame handling |
| [build-2-voice-and-stream.md](history/build-2-voice-and-stream.md) | Build 2: voice commands and ESP32 MJPEG streaming |
| [build-3-eyewear.md](history/build-3-eyewear.md) | Build 3: eyewear workflow, temple audio, background sessions |
| [build-3-experiment-readme.md](history/build-3-experiment-readme.md) | Build 3: the repository README of that time |

## Design vs current app

The manuscript describes the target system, and the app is a companion demo on the way to it. Known gaps:

| Area | Design (manuscript) | Current app |
| --- | --- | --- |
| Mode selection | Automatic: phone-connected mode when both links are up, standalone mode otherwise | The **Automatic** preference matches this; **Full Perception** and **Standalone Perception** can also be chosen manually |
| Minimum Android | Android 14+ with hardware acceleration | `minSdk = 24` (Android 7.0) |
| Speech output | Pre-recorded clips on the glasses (MAX98357A), triggered by phrase IDs over BLE | Android TTS through a paired Bluetooth audio device |
| Glasses ↔ phone link | Direct Wi-Fi for frames plus BLE for ToF, phrase IDs and threshold | BLE link to the XIAO firmware (see the [firmware README](../firmware/README.md)); frames over the firmware's `:81/stream` endpoint |
| Segmentation | 10 classes, fine-tuned on Philippine NoIR data | Epoch-16 Cityscapes adaptation with 7 of 10 classes active, used only in the image and phone-camera test tools |
| Object detection | FOMO v2 on the phone and the glasses | Not implemented |
| ToF ranging and fusion | VL53L1X fused with FOMO and Fast-SCNN | Firmware targets a VL53L1X but has not been flashed; the app does not fuse it yet |
| Alert rules | Issued on entering a hazard state, suppression interval, corridor only, adjustable threshold | Guidance engine filters scripted events by user preferences |
