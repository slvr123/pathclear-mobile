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
I list every document in [the docs index](docs/README.md).

## Repository layout

I keep the whole PathClear project in this one repository so the app and the glasses never need a second checkout.

| Folder | What it is | Built with |
| --- | --- | --- |
| `mobile/` | Flutter companion app (Android, web preview) | Flutter |
| `firmware/` | Arduino firmware for the glasses (XIAO ESP32S3 Sense): camera stream, ToF distance alerts, voice clips, BLE link | Arduino IDE |
| `prototype/` | Compiled web prototype, kept for reference | — |
| `docs/app/` | Companion app design, accessibility, and verification log | — |
| `docs/adr/` | Architecture decision records | — |
| `docs/history/` | Guides for earlier builds of the camera experiment | — |

The firmware is not part of the Flutter build: `flutter` commands never read `firmware/`, and the app does not compile against it.
The two meet only at runtime, over the BLE service and the `:81/stream` endpoint the firmware exposes.
I describe wiring, flashing, bring-up tests, and that BLE interface in [the firmware README](firmware/README.md).

## Run

I use Flutter 3.41.5 and Dart 3.11.3.
Android 7.0 / API 24 or newer is required.
No account, backend, or API key is needed.

From this repository root:

```powershell
cd mobile
flutter pub get
flutter devices
flutter run -d <device-id>
```

For the configured emulator, from `mobile/`:

```powershell
flutter emulators --launch PathClear_API_36
flutter run -d emulator-5554
```

For a browser preview:

```powershell
flutter run -d chrome
```

I can preview the companion interface and save browser-local preferences on the web.
Android speech and Bluetooth audio routing are available only in the Android app.
In VS Code, I select **PathClear companion Android** or **PathClear companion UI preview**.

## Demonstrate the companion

1. I complete the introduction and check **Ready for a demo** on Home.
2. I choose **Automatic**, **Full Perception**, or **Standalone Perception** using **Choose processing mode**.
3. I customize a guidance profile and alert categories in **Guidance**.
4. I use **Device > Demo device scenario** to simulate phone processing availability, disconnection, or a missing sensor.
5. I select **Synchronize demo settings** and check the simulated acknowledgment.
6. I return Home and select **Start demo guidance** to receive scripted examples.
7. I enable **Speak demo guidance** in Settings or explicitly select **Test speech output**.
8. I open **Settings > Test model with an image** and choose a local photo or the bundled sample to inspect actual model predictions.
9. I open **Settings > Test with phone camera**, start the camera, and select a single frame or repeated analysis.

I keep the main screens short and move speech options, alert categories, timing controls, and demo scenarios behind labeled entries.
The phone-camera tool stops capture when backgrounded or closed, uses the same bundled model, and does not persist image-test history.
I keep it as a model-testing option; phone-camera predictions do not supply ToF readings or live glasses guidance.

I recommend phone processing when connected and retain manual Full and Standalone choices.
Automatic remains the default and prefers phone processing.
The image test uses the existing epoch-16 model with seven active categories and does not measure distance or validate scene accuracy.
ToF distance sensing lives on the glasses: the firmware targets a VL53L1X, but it has not been flashed, and the app does not read it yet.

I label spoken examples with "Demo" so they cannot be mistaken for live observations.
The phone demo pauses when the app leaves the foreground.
Actual hands-free guidance on glasses remains future integration work.

## Source map

| File or folder | Responsibility |
| --- | --- |
| `mobile/lib/main.dart` | Companion composition with mock services |
| `mobile/lib/controllers/companion_controller.dart` | Device state, persistence, mode selection, sessions, and sync |
| `mobile/lib/model/pathclear_event.dart` | Shared perception events |
| `mobile/lib/model/device_state.dart` | Device status and mode availability |
| `mobile/lib/model/companion_settings.dart` | Preferences, profiles, and device sync payload |
| `mobile/lib/services/companion_*.dart` | Storage, device/sync interfaces, and Android speech adapter |
| `mobile/lib/services/perception_service.dart` | Perception interface and scripted mock |
| `mobile/lib/services/guidance_engine.dart` | Event filtering and messages |
| `mobile/lib/ui/companion_*.dart` | Shell, Home, Device, Settings, and reusable controls |
| `mobile/lib/ui/guidance_preferences_page.dart` | Profile, category, detail, frequency, and warning choices |
| `mobile/lib/ui/processing_mode_page.dart` | Automatic, Full, and Standalone preferences |
| `mobile/lib/experimental_main.dart` | Preserved camera/model experiment |
| `mobile/test/companion_*.dart` | Behavior, storage, speech, and accessibility tests |
| `mobile/integration_test/companion_test.dart` | Android workflow and native speech checks |

## Verify and build

From `mobile/`:

```powershell
flutter analyze
flutter test
flutter test integration_test/companion_test.dart -d emulator-5554
flutter build apk --debug
```

The APK is written to `mobile/build/app/outputs/flutter-apk/app-debug.apk`.
I keep handoff APKs and preview images in the ignored `artifacts/` folder.
Production signing and distribution are not configured.

I launch the preserved experiment only when I explicitly need it:

```powershell
flutter run -t lib/experimental_main.dart -d <android-device-id>
```

The older build-2/build-3 guides describe that experiment, not the default companion.
