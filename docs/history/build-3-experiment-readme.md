# PathClear Android - build 3 experiment README

> Historical: this was the repository README for build 3 of the camera and inference experiment, not the current companion app or `firmware/`.
> I launch the companion app from `mobile/lib/main.dart` and the older experiment from `mobile/lib/experimental_main.dart`.

I am building the Android app in `mobile/` using Flutter.
The original repository contained a compiled React bundle inside `index.html`, without the original components, package manifest or build configuration.
I preserved that prototype unchanged in `prototype/` and rebuilt the Android foundation as editable source.
I use a spacious teal interface with large labeled controls and optional dark appearance.

## Run locally

Open this repository folder in VS Code with the Flutter extension.
Select an Android device, then use the **PathClear Android** launch configuration.
Alternatively:

```powershell
cd mobile
flutter pub get
flutter run -d <device-id>
```

I developed this with Flutter 3.41.5 and Dart 3.11.3.
Android 7.0 / API 24 or newer is required.
No backend, account or API key is required.

## What is implemented

- Three primary screens: Home, Device, and Settings, with optional name entry.
- Epoch-16 TFLite inference on a worker isolate with a model hash check.
- A bundled reference check, photo analysis, phone-camera captures and sequential repeated analysis.
- ESP32 MJPEG input through `/stream`, with `/capture` compatibility, bounded frame reads, timeouts and no redirects.
- A segmentation overlay tied to the exact analyzed frame, with result age and class area percentages.
- Spoken commands, adjustable feedback and audio checks for a separate Bluetooth temple speaker.
- A screen-independent ESP32 session with Android foreground-service notification controls.
- Diagnostics for model checks, photo/phone-camera testing, overlays and recent results.
- Permission errors, unavailable services and disconnected sensor states are shown explicitly.

I removed the prototype's simulated identity checks, canned sensor readings, obstruction warnings and safe-route claims.
This is an integration baseline, not a validated walking aid.
ToF distance, navigation guidance and route planning are still pending.

## Source layout

| Folder | Responsibility |
| --- | --- |
| `mobile/lib/ui/` | Screens, reusable controls and theme |
| `mobile/lib/controllers/` | Application state, cancellation and persistence coordination |
| `mobile/lib/services/` | TFLite worker, storage, speech and ESP32 HTTP transport |
| `mobile/lib/model/` | Data models, exact preprocessing and output decoding |
| `mobile/assets/model/` | Frozen TFLite model and interface specification |
| `mobile/assets/reference/` | Reference input and expected output for integration checks |
| `mobile/test/` | Model-contract, transport, state and widget tests |
| `mobile/integration_test/` | Native Android model verification |
| `prototype/` | Preserved web bundle, for reference only |

I do not edit compiled output to change the app.
Build output, local settings and logs are ignored by Git.

## Check and build

```powershell
cd mobile
flutter analyze
flutter test
flutter test integration_test/model_test.dart -d <android-device-id>
flutter build apk --debug
```

The debug APK is written to `mobile/build/app/outputs/flutter-apk/app-debug.apk`.
It is for local review; production signing and distribution are not configured.
The browser target is a UI preview and deliberately does not run TFLite.

## First phone test

1. Open the app and complete local onboarding.
2. Open **Settings → Diagnostics & testing → Run model check** and check reference-mask agreement.
3. Use **Photo & camera testing** to inspect a known photo or the phone camera.
4. Save the replacement ESP32 stream URL in Device, for example `http://192.168.1.100:81/stream`, and check the camera on the same Wi-Fi network.
5. Pair Bluetooth audio, play the Device audio check and confirm that it was heard through the intended output.
6. Choose Start PathClear on Home and allow session notifications.
7. Tap Voice command for each command, or use the session notification to Pause, Repeat or Mute.
8. Verify background and locked-phone operation on the intended physical phone before field testing.

For emulator speech testing, I explicitly enable **Phone audio for testing** in Diagnostics, then complete the Device audio check.
That override resets when the app process restarts.

See [the Android handoff](android-baseline-handoff.md) for the model contract and remaining device checks.

I describe the current workflow, audio routing and remaining hardware checks in [the build-3 eyewear guide](build-3-eyewear.md).
The earlier [voice and stream guide](build-2-voice-and-stream.md) describes build 2 and is retained for history.
