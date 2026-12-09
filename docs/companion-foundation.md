# PathClear companion foundation

I updated the companion foundation on 2026-10-03.
I preserve the existing Flutter setup and experiments while changing the default launch to the new companion workflow.
I keep this implementation on `codex/pathclear-companion-app`, preserving existing uncommitted files and staged prototype moves.

## Original architecture

I found Flutter 3.41.5, Dart 3.11.3, Material 3, `ChangeNotifier` controllers, and constructor-injected services.
The old app used local onboarding, three Home/Device/Settings tabs, and pushed diagnostics and camera pages.
It handled ESP32 HTTP/MJPEG transport, TFLite inference on an isolate, overlays, local activity, speech commands, Bluetooth audio checks, and Android foreground sessions.
The Android bridge already provided offline TTS and explicit output routing.

I reuse `AppCard`, `PageBody`, `SectionTitle`, the teal light/dark theme, shared preferences, `DevicePlatform`, and `DeviceSpeech`.
I retain the existing camera, transport, segmentation, voice, session, native services, reference assets, and tests behind `experimental_main.dart`.
I verified their references through the old shell, diagnostics, session pages, controllers, and tests before retaining them.
I did not remove any source files.
I now also expose the existing segmentation engine through an isolated image test in the default companion launch.
I pause demo guidance before opening this page and release the interpreter when the page closes.
I can select a local image or use the bundled sample, then inspect the resized image, prediction overlay, class area percentages, and inference time.
I keep the model and its preprocessing unchanged; this restores a diagnostic function and does not connect predictions to live guidance.
The test does not upload images or write result history.
I keep the compiled web bundle in `prototype/` as a historical reference.

I retain the runtime dependencies: Flutter, Cupertino icons, `tflite_flutter`, `camera`, `image`, `image_picker`, `shared_preferences`, `http`, `crypto`, and `speech_to_text`.
I add only a direct test dependency on the already-installed `shared_preferences_platform_interface`, using its official in-memory backend for storage tests.
I do not add a production package.

## Changed files and navigation

| Area | Files and purpose |
| --- | --- |
| Launch | `mobile/lib/main.dart` launches the companion; `experimental_main.dart` preserves the earlier launch |
| Models | `model/pathclear_event.dart`, `device_state.dart`, `companion_settings.dart` |
| State | `controllers/companion_controller.dart` coordinates injected services and publishes state |
| Services | `companion_store.dart`, `companion_device.dart`, `companion_audio.dart`, `perception_service.dart`, `guidance_engine.dart` |
| UI | `companion_app.dart`, `companion_components.dart`, `companion_home.dart`, `companion_device_page.dart`, `companion_settings_page.dart`, `guidance_preferences_page.dart`, `processing_mode_page.dart` |
| Checks | `test/companion_*.dart`, `integration_test/companion_test.dart`, `tool/render_companion_test.dart` |
| Metadata | `pubspec.yaml`, package-manager-generated lockfile, VS Code launch configuration, README, and this report |

I expose four tabs: Home, Guidance, Device, and Settings.
Processing Mode and Device Information sit one level below their parent screens.
Home places its Start/Pause control before the detailed status list.
Settings links to Guidance instead of repeating every preference.
I preserve the previous README as `docs/experimental-android.md`.

## Contracts and modes

I use `PathClearEvent` for type, direction, optional distance, priority, optional confidence, source, and timestamp.
Sources are phone, standalone, and ToF.
Types include obstacle, vehicle, person, crosswalk, path direction, stairs, distance, and system status.
I keep events independent of widgets and model-specific tensors.

I use `PathClearDeviceState` for connection, reported current mode, optional battery, camera/ToF readiness, both pipeline readiness flags, and last synchronization.
I require a phone-device link, camera, distance sensor, and the selected pipeline for this demonstration.
These demo gates are not calibrated physical walking requirements.
I distinguish a saved mode preference from the device-reported mode so an unacknowledged future command cannot silently look successful.

I inject `PathClearDeviceRepository`, `PerceptionService`, `CompanionStore`, `SettingsSyncService`, and `CompanionAudio` into the controller.
The default composition uses mock device, perception, and sync services, persistent phone preferences, and the existing Android speech bridge.
I isolate scenario controls behind `DemoDeviceControls` so real communication does not need demo actions.

| Scenario | Mock state |
| --- | --- |
| Phone available | Linked glasses, 78% battery, camera/ToF ready, and both pipelines available |
| Phone processing unavailable | Linked glasses with standalone processing available and phone processing unavailable |
| Glasses disconnected | No phone link; battery and live sensor status are unknown |
| Distance sensor unavailable | Linked glasses with a sensor failure; guidance cannot start |

I default to Automatic, preferring Full Perception and falling back to Standalone when phone processing is unavailable.
Explicit Full does not silently fall back.
Explicit Standalone uses the glasses pipeline when available.
I recommend connected phone processing for the planned richer scene understanding while keeping both manual choices visible.
That recommendation is an architecture choice, not a measured comparison between the two pipelines.
A disconnected phone cannot verify whether independently operating glasses are active, so I show unknown live status.
Changing modes or losing the active pipeline pauses the running demo.
Automatic selects the available fallback, but I restart examples explicitly from Home after that change.
Continuous physical failover is pending.

## Camera connection and ToF follow-up

I retain the local HTTP/MJPEG camera transport in the experimental launch.
For a phone-hosted network, I configure the ESP32 as a Wi-Fi station joining the phone's 2.4 GHz hotspot and use its assigned private IPv4 address in the camera screen.
The camera and inference data path is local; a home router and internet connection are not part of that path.
I still need to verify hotspot behavior, addressing, and reconnects on the actual phone and camera firmware.
An ESP32-CAM board with camera, suitable power, flashed camera-server firmware, and an Android phone is enough for the first camera-link test.
A USB programmer is also needed if that board cannot be flashed directly over USB.
This does not test ToF, glasses audio, or the new companion's mock device transport.
I retain ToF as a separate measured-distance input for obstacle warnings, with sensor model confirmation, wiring, firmware readings, and timestamped app integration still pending.
I found an existing `CameraWebServerWithTOF` sketch beside this repository that targets VL53L1X and prints millimeter readings to serial.
I still need to confirm the physical module and carry valid, timestamped readings to the app; serial output is not app integration.

## Preferences and synchronization

I store versioned companion preferences under `pathclear.companion.v1`.
I preserve the earlier `pathclear.local.v1` settings and history.
On first use, I reuse dark appearance, speech speed, and the TalkBack overlap preference.
I require the new companion introduction and leave automatic speech off until enabled.
I do not overwrite unreadable or unsupported data, and failed writes retain the prior preferences.

I provide Minimal Alerts, Balanced, Detailed, and Custom profiles.
Individual guidance changes select Custom.
Presets preserve appearance and audio output preferences.
The versioned device payload includes mode and guidance/speech choices, excluding phone-only appearance, onboarding, and output routing.
Mock synchronization copies a snapshot into memory and returns a simulated acknowledgment time.
I track the exact acknowledged payload, so relevant preference changes become pending while theme changes do not.
Disconnection invalidates the acknowledgment, and a device change during sync cannot produce a false success.
I do not claim that settings reached ESP32 storage.

## Guidance and accessibility

I convert events to plain messages in `GuidanceEngine`, separate from UI widgets.
I filter disabled categories, invalid telemetry, stale/future timestamps, and obstacle examples beyond the selected warning preference.
I apply alert spacing while allowing urgent events to bypass it.
Message detail controls distance and source descriptions without exposing model thresholds.
Crosswalk and path messages report observations without promising safe travel.

The mock emits scripted examples immediately and every six seconds.
I prefix spoken examples with "Demo" and label displayed results as scripted examples.
I pause the phone demo when backgrounded and cancel pending speech before late playback can occur.
I reuse Android offline TTS, with phone-speaker and Bluetooth output choices.
Automatic speech yields to TalkBack by default; explicit speech tests and Repeat remain available.

I use standard labeled buttons, switches, radio groups, and navigation destinations with semantic roles and states.
I mark headings, merge status labels and values, and represent statuses with words as well as color.
Status changes are announced politely through the message card's live region, which every tab shows: operating mode change, glasses disconnected or reconnected, demo guidance started, stopped or paused, battery low (once each time the level drops to 20 % or below; unknown never counts as low), and errors.
Individual guidance messages are not mirrored to TalkBack: the glasses already speak them. The Home "Latest demo message" text and Repeat button stay, without a live region, and the Home readiness line is no longer a second live region.
I use reading-order focus traversal, scrollable pages, large touch targets, and the system text scaler.
Status rows stack on narrow screens or with large fonts.
When Android's high-contrast text setting is on (API 34+), the app switches to high-contrast light and dark themes: secondary text matches primary text, and outlines, dividers and the selected-tab indicator are darkened to at least 3:1 (outlines 4.5:1).

## Initial foundation verification

I first ran the existing 29 Flutter tests successfully.
I added companion workflow, mode, persistence, sync, event filtering, speech cancellation, lifecycle, and accessibility tests.
All 57 Flutter tests passed, and static analysis reported no issues.
Accessibility checks cover 320-pixel screens in light/dark themes at 1x, 2x, and 3x text size, including labels, touch targets, contrast at normal scale, and selected radio semantics.
I rendered and inspected the four companion screens with real fonts.
Both Android companion integration tests passed on `PathClear_API_36`: setup/preferences/mode fallback/mock synchronization and the existing offline TTS route.
Emulator speech completion confirms the software route, not physical audibility.
I built the build-4 debug APK and the browser target successfully.
I installed build 4, checked its normal launch, and verified separate Android accessibility nodes for readiness, connection, and processing status.
I keep the handoff at `artifacts/PathClear-1.0.0-build4-companion-debug.apk`.
Its SHA-256 is `e9d4584b825702994cb52a15cb9fc212167b0a591ce724c493a92268849ce65a`.
I reviewed the original mobile file hashes and confirmed that existing model assets and experimental source remained unchanged, apart from the intended entry point, package metadata, generated lockfile, and mobile README changes.

## Image-testing follow-up verification

I restored image testing on 2026-10-03 and passed all 61 Flutter tests with clean static analysis.
The added checks cover navigation that pauses guidance, selected-image delivery and displayed results, picker cancellation, oversized input, and leaving during an in-flight inference.
I built and launched the updated Android debug app on `PathClear_API_36`.
I opened Settings, selected the image test, used Android's actual photo picker to select the reference street image, and inspected the returned overlay and class area labels.
The emulator reported 423 ms for that model invocation; this excludes selection, decoding, resizing, and rendering and is not a physical-phone benchmark.
I saved the inspected screenshot as `artifacts/companion-image-test.png` and the native accessibility result as `artifacts/image-result-ui.xml`.
I confirmed that the bundled model SHA-256 remains `7da27f10d6d3c3909826860cae1fac93d8c6007656b10bf1f0ba5ba3bc595d48`.
The current APK is `mobile/build/app/outputs/flutter-apk/app-debug.apk`; the earlier named build-4 handoff above describes the initial foundation and has not been replaced.

## Future work and known limits

| Integration | Next step |
| --- | --- |
| ESP32 | Replace the device repository with telemetry and acknowledged mode commands; define discovery, framing, reconnects, capabilities, and firmware identity |
| Fast-SCNN | Add phone perception after the final interface and locally fine-tuned artifact are ready; map outputs to events without treating segmentation as distance |
| FOMO/CNN | Run inference on glasses and convert supported detections to events with source and timestamps |
| ToF | Supply calibrated distance readings with timestamps/validity, then associate them with detections where supported |
| Settings sync | Send versioned payloads, require revision-specific acknowledgments, read back device state, and handle conflicts and persistence failures |
| Hands-free operation | Connect actual audio/control paths and define continuous fallback plus background/locked-phone behavior before walking sessions |

I need real-device tests for reconnection, stale telemetry, audio routing and audibility, background behavior, and glasses settings persistence.
I also need TalkBack and low-vision usability sessions on physical phones.
Widget semantics and emulator checks do not establish practical accessibility or physical walking safety.
The browser preview cannot provide Android speech.
Demo scenarios reset on restart; user preferences persist, while demo sync acknowledgments do not.
I preserve the old native permissions and model assets for the separate experiment, and will review them before a companion-only release.
The earlier build-3 APK and guides describe the camera experiment.
Production signing, real hardware integration, and model-driven live guidance remain pending.
I keep exact launch and verification commands in the [README](../README.md).

## Simpler interface and phone-camera follow-up

I subsequently simplified the main screens and added phone-camera model testing alongside photo selection.
I document the current visual direction, hotspot setup, and 62-test verification in [the interface follow-up](companion-ui-direction.md).
Earlier screenshots and build-4 handoff details above describe the preceding foundation.
