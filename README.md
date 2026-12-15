# PathClear

PathClear is our smart-glasses thesis project for visually impaired individuals: glasses with a camera, a ToF distance sensor and a speaker, paired with an Android companion app.
This repository holds both halves, the app in `mobile/` and the glasses firmware in `firmware/`.

## Companion app

I use Flutter to build the setup and customization companion.
I keep Home, Guidance, Device, and Settings accessible through four labeled tabs.
Device status, pipeline readiness, battery readings, and guidance examples are explicitly marked as simulated.
I run the existing bundled Fast-SCNN model in the photo and phone-camera tests under Settings.
Live companion guidance still uses scripted examples; phone and standalone perception integration remain pending.

I preserve the earlier Flutter camera experiment behind `mobile/lib/experimental_main.dart` and the compiled web prototype in `prototype/`.
I describe the architecture and future integration work in [the companion implementation report](docs/app/companion-foundation.md).
I list every document in [the docs index](docs/README.md), including the thesis design docs and [the glossary](docs/glossary.md).

## Repository layout

I keep the whole PathClear project in this one repository so the app and the glasses never need a second checkout.

| Folder | What it is | Built with |
| --- | --- | --- |
| `mobile/` | Flutter companion app (Android, web preview) | Flutter |
| `firmware/` | Arduino firmware for the glasses (XIAO ESP32S3 Sense): camera stream, ToF distance alerts, voice clips, BLE link | Arduino IDE |
| `prototype/` | Compiled web prototype, kept for reference | — |
| `docs/design/` | Target system design from the thesis manuscript | — |
| `docs/app/` | Companion app design, accessibility, and verification log | — |
| `docs/adr/` | Architecture decision records | — |
| `docs/history/` | Guides for earlier builds of the camera experiment | — |

The firmware is not part of the Flutter build: `flutter` commands never read `firmware/`, and the app does not compile against it.
The two meet only at runtime, over the BLE service and the `:81/stream` endpoint the firmware exposes.
I describe wiring, flashing, bring-up tests, and that BLE interface in [the firmware README](firmware/README.md).

## Requirements

- Flutter 3.41.5 and Dart 3.11.3
- Android 7.0 (API 24) or newer
- No account, backend, or API key

## Run

From the repository root:

```powershell
cd mobile
flutter pub get
flutter devices
flutter run -d <device-id>
```

On the configured emulator, from `mobile/`:

```powershell
flutter emulators --launch PathClear_API_36
flutter run -d emulator-5554
```

In VS Code, pick **PathClear companion Android** or **PathClear companion UI preview** and press F5.

### Browser preview

```powershell
flutter run -d chrome
```

The web build shows the interface and saves preferences in the browser.
Speech and Bluetooth audio routing work only in the Android app.

## Demo walkthrough

1. Complete the introduction, then check **Ready for a demo** on Home.
2. Open **Choose processing mode** and pick **Automatic**, **Full Perception**, or **Standalone Perception**.
   Automatic is the default and prefers phone processing when connected.
3. In **Guidance**, customize a guidance profile and alert categories.
4. In **Device > Demo device scenario**, simulate phone processing availability, disconnection, or a missing sensor.
5. Select **Synchronize demo settings** and check the simulated acknowledgment.
6. Back on Home, select **Start demo guidance** to receive scripted examples.
7. In Settings, enable **Speak demo guidance** or select **Test speech output**.
8. Open **Settings > Test model with an image** and pick a local photo or the bundled sample to see real model predictions.
9. Open **Settings > Test with phone camera**, start the camera, and analyze a single frame or repeatedly.

Notes:

- The phone demo pauses when the app leaves the foreground.
- The phone-camera test stops capturing when backgrounded or closed and keeps no history.
  It is a model test only: it supplies no ToF readings and no live glasses guidance.
- Spoken examples are labeled "Demo" so they cannot be mistaken for live observations.
- The image test uses the epoch-16 model with seven active categories; it does not measure distance or validate scene accuracy.
- ToF distance sensing lives on the glasses: the firmware targets a VL53L1X, but it has not been flashed, and the app does not read it yet.
- Hands-free guidance on the glasses remains future integration work.

## Source map

All paths are under `mobile/`.

| File or folder | Responsibility |
| --- | --- |
| `lib/main.dart` | Companion composition with mock services |
| `lib/controllers/companion_controller.dart` | Device state, persistence, mode selection, sessions, and sync |
| `lib/model/pathclear_event.dart` | Shared perception events |
| `lib/model/device_state.dart` | Device status and mode availability |
| `lib/model/companion_settings.dart` | Preferences, profiles, and device sync payload |
| `lib/services/companion_*.dart` | Storage, device/sync interfaces, and Android speech adapter |
| `lib/services/perception_service.dart` | Perception interface and scripted mock |
| `lib/services/guidance_engine.dart` | Event filtering and messages |
| `lib/ui/companion_*.dart` | Shell, Home, Device, Settings, and reusable controls |
| `lib/ui/guidance_preferences_page.dart` | Profile, category, detail, frequency, and warning choices |
| `lib/ui/processing_mode_page.dart` | Automatic, Full, and Standalone preferences |
| `lib/experimental_main.dart` | Preserved camera/model experiment |
| `test/companion_*.dart` | Behavior, storage, speech, and accessibility tests |
| `integration_test/companion_test.dart` | Android workflow and native speech checks |

## Verify and build

From `mobile/`:

```powershell
flutter analyze
flutter test
flutter test integration_test/companion_test.dart -d emulator-5554
flutter build apk --debug
```

The APK is written to `mobile/build/app/outputs/flutter-apk/app-debug.apk`.
Handoff APKs and preview images go in the git-ignored `artifacts/` folder.
Production signing and distribution are not configured.

## Preserved camera experiment

Run it only when you need it:

```powershell
flutter run -t lib/experimental_main.dart -d <android-device-id>
```

The build-2 and build-3 guides in [docs/history/](docs/history/) describe this experiment, not the companion app.
