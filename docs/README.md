# PathClear documentation

How to run and build the app is in the [repository README](../README.md).
How to wire, flash and test the glasses is in the [firmware README](../firmware/README.md).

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
| [0004-wcag-22-aa-self-assessed-target.md](adr/0004-wcag-22-aa-self-assessed-target.md) | The companion app targets WCAG 2.2 AA plus three AAA criteria, self-assessed |

## Earlier builds (`history/`)

These describe the camera experiment behind `mobile/lib/experimental_main.dart` and the earlier ESP32-CAM firmware. They are kept for the record, not as current instructions.

| Document | Build |
| --- | --- |
| [android-baseline-handoff.md](history/android-baseline-handoff.md) | First Android baseline: model contract and frame handling |
| [build-2-voice-and-stream.md](history/build-2-voice-and-stream.md) | Build 2: voice commands and ESP32 MJPEG streaming |
| [build-3-eyewear.md](history/build-3-eyewear.md) | Build 3: eyewear workflow, temple audio, background sessions |
| [build-3-experiment-readme.md](history/build-3-experiment-readme.md) | Build 3: the repository README of that time |
