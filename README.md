# PathClear

PathClear is our smart-glasses thesis project for visually impaired individuals: glasses with a camera, a ToF distance sensor and a speaker, paired with an Android companion app.
This repository holds both halves, the app in `mobile/` and the glasses firmware in `firmware/`.

## Companion app

I use Flutter to build the setup and customization companion.
I keep Home, Guidance, Device, and Settings accessible through four labeled tabs.
I use the Android app for stationary testing with the glasses.
The web preview and mock integration tests use simulated devices.
I keep the wearer controls on the four main tabs and put camera tests, mask previews and simulations in Developer tools.
The glasses use fixed recordings, while the phone can read setup steps and device status in English or Filipino with a matching offline voice.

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

The web build retains the earlier simulated companion and saves preferences in the browser.
I use the Android build to check the wearer interface, camera tests, speech and glasses connection.

## Android walkthrough

1. Choose English or Filipino and select **Set up my glasses**.
   **Read introduction** plays the instructions on demand.
   During narration, activate the same button again to **Stop reading**.
   **Go to Home** skips the walkthrough.
2. In **Device > Guided setup**, check Bluetooth, camera Wi-Fi, sensor status and speaker output.
   **Read the next steps aloud** enables narration during this walkthrough.
   If TalkBack pauses automatic narration, use **Read this step** to hear the numbered instructions.
   The phone speech test checks a separate audio output.
   Confirm the glasses speaker only after hearing its startup announcement.
3. In **Guidance**, choose the alert categories, clip spacing and warning distance.
   Select **Send distance to glasses** to write the threshold and check the reported value.
4. On **Home**, use **Read status aloud** and follow the primary action.
   If Bluetooth search fails, open **Device > Open app permissions**, check Nearby devices, then return to **Device > Reconnect glasses**.
   Choose **Read device status** for the reported mode, warning distance, battery, network and speaker details.
   Start live alerts only during a stationary test and keep the app open.
   Waiting for a connection or sensor reading is different from confirmed phone alerts.
   **Stop** ends phone alerts from any tab.
   The glasses can still issue standalone distance alerts.
5. **Device > Companion view** shows a read-only summary on the same phone.
   **Distance check** compares a fresh sensor reading against a measured target without changing the sensor calibration.
6. In **Settings**, choose large controls, vibration feedback, dark appearance and phone speech preferences.
   Developer tools and technical report fields use English.

### Testing without glasses

Open **Device > Developer tools** or **Settings > Developer tools**.
Stop a live test before opening an independent test.

- **Offline testing** runs the model on a bundled sample and shows the color key with the mask.
- **Test model with an image** accepts a local photo or bundled sample.
- **Test with phone camera** analyzes a single frame or repeats until stopped.
- **Demonstration** plays explicitly labeled simulation examples through phone speech without sending alerts to the glasses.

I use **Settings > Session history** to review completed tests, save CSV through the Android file picker or delete local history.
Logging is on by default and can be disabled under **Save test history**.
I keep the last 20 sessions with up to 200 timestamped entries per session.
Totals include all processed frames, even when earlier entries have rolled off.
CSV timestamps use UTC.
The reports contain no images, audio or Wi-Fi credentials.
Alert commands count successful writes to the glasses and cannot verify that the wearer heard them.
The Bluetooth loss counter measures connection drops during a session.
Deleting local history leaves previously exported files in place.

## Simulated web walkthrough

1. Complete the introduction, then check **Ready for a demo** on Home.
2. Open **Choose processing mode** and pick **Automatic**, **Full Perception**, or **Standalone Perception**.
   Automatic is the default and prefers phone processing when connected.
3. In **Guidance**, customize a guidance profile and alert categories.
4. In **Device > Demo device scenario**, simulate phone processing availability, disconnection, or a missing sensor.
5. Select **Synchronize demo settings** and check the simulated acknowledgment.
6. Back on Home, select **Start demo guidance** to receive scripted examples.
7. Use the Android app to hear phone speech and test the glasses.

## Source map

All paths are under `mobile/`.

| File or folder | Responsibility |
| --- | --- |
| `lib/main.dart` | Android glasses integration and separate mock services |
| `lib/ui/wearer_pages.dart`, `lib/ui/accessible_setup.dart` | Android wearer controls, setup and companion checks |
| `lib/ui/research_tools.dart`, `lib/services/session_log.dart` | Diagnostic sessions, local history and CSV reports |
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
