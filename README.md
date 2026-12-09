# PathClear companion app

The Flutter setup and customization companion for the PathClear smart-glasses thesis project.
It has four labeled tabs: **Home**, **Guidance**, **Device**, and **Settings**.

## What is real and what is simulated

| Real | Simulated or pending |
| --- | --- |
| Bundled Fast-SCNN model (epoch 16) in the photo and phone-camera tests under Settings | Device status, pipeline readiness, battery readings, and device sync |
| Preferences, guidance profiles, and alert categories (saved locally) | Live guidance: scripted examples, each spoken with a "Demo" label |
| Android speech through a paired Bluetooth audio device | Phone and standalone perception integration |
| | ToF distance sensing (sensor model still to confirm) and hands-free guidance on the glasses |

The image test uses seven active categories. It does not measure distance or validate scene accuracy.

## Documentation

- [docs/README.md](docs/README.md): index of all docs, and the gaps between the thesis design and this app
- [CONTEXT.md](CONTEXT.md): domain terms
- [docs/app/companion-foundation.md](docs/app/companion-foundation.md): architecture and future integration work
- [docs/history/experimental-android.md](docs/history/experimental-android.md): the previous README

The earlier camera experiment lives in `mobile/lib/experimental_main.dart`, and the compiled web prototype in `prototype/`.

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
