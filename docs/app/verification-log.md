# Verification log

Dated records of builds, automated test runs, and manual checks, oldest first. New results go at the end.
The build 2 and build 3 sections describe the camera experiment; later sections describe the companion app.

## Android baseline - 2026-09-30

I verified the application source with Flutter 3.41.5 and Dart 3.11.3 on Windows.

| Check | Result |
| --- | --- |
| Static analysis | No issues |
| Unit and widget suite | 9 tests passed |
| Reference photo preprocessing | Every RGB value within 0.000001 of exported TensorFlow input |
| Native Android TFLite reference mask | 100% pixel agreement |
| Native photo decode, preprocess and inference path | 100% pixel agreement with the reference mask |
| Android debug compilation | Successful |

I ran native inference on the dedicated `PathClear_Test_36` emulator with Android API 36 and x86_64.
The photo invocation reported 281 ms for tensor input and model inference on that emulator.
That measurement excludes image decoding, resizing and display rendering, and does not represent physical-phone performance.

The nine automated tests cover fractional resize samples, the full reference input, inactive class gates, corrupt storage protection, save failure recovery, canceled and overlapping inference requests, private-address validation, invalid camera responses, and single-tap onboarding with all five tabs at a 360-pixel logical width.

I preserved the original prototype files unchanged.
The new application is on the local `app/android-foundation` branch and has not been pushed to GitHub.

I have not yet verified the physical phone camera, an actual ESP32 stream, GPS fixes, installed TTS voices, ToF transport or walking guidance on hardware.
I will treat those as separate device checks rather than infer that they work from emulator inference or UI tests.

## Review APK

I built and installed the normal app entry point, separate from the integration-test APK.
The review build is `mobile/build/app/outputs/flutter-apk/app-debug.apk` (201,054,260 bytes).
Its SHA-256 is `e4b756a4c598c72f550bc3c48bb1cc9a36647516f47d9563dfc8da300630909d`.
It includes Android ARM32, ARM64 and x86_64 debug binaries, which makes it larger than a future release build.

I stopped and removed the disposable test emulator after verification to recover its disk space.
The pre-existing emulators and their data were preserved.

## Build 2 - voice commands and ESP32 streaming

I added explicit microphone sessions for short English commands, automatic spoken results, connection feedback and a visible feedback switch.
I changed the default camera input to ESP32 MJPEG `/stream` and retained explicit `/capture` compatibility.
The camera connection now requires receiving a complete JPEG before success is announced.

I ran static analysis with no issues and all 18 unit, controller, HTTP and widget tests passed.
The new checks include final-only command execution, duplicate and canceled recognition results, unavailable recognition recovery, command-to-camera-to-feedback flow, JPEG markers split across network chunks, stream limits, timeouts and a real loopback HTTP server.
Recognition transcripts and spoken-output calls are simulated in automated voice-flow tests; these tests do not establish microphone accuracy or audible output on a physical phone.

The epoch-16 model file remains unchanged at SHA-256 `7da27f10d6d3c3909826860cae1fac93d8c6007656b10bf1f0ba5ba3bc595d48`.
Its seven active labels remain Road, Sidewalk, Person, Vehicle, Boundary, Obstacle and Vegetation.
The previous native reference-mask check is recorded above; I did not retrain or replace the model for this update.

The physical ESP32 camera is broken and a replacement is on order.
I still need to verify the new module's stream URL, actual Wi-Fi behavior, phone microphone recognition and audible TTS on the target hardware.

I built the final APK successfully and verified version code 2, microphone permission, camera permission and all three Android CPU architectures in the packaged manifest.
The packaged TFLite file also matches the frozen baseline hash.
The review artifact is `artifacts/PathClear-1.0.0-build2-debug.apk` (190,516,025 bytes).
Its SHA-256 is `78a5f4967f45732441ebe114411f4364a7f556088ca26b06122fa74a7b931042`.

## Interactive emulator check - build 2

I created `PathClear_API_36` because the existing Medium Phone emulator had only 363 MB of internal storage free.
I preserved the existing emulator's apps and data.
The new emulator uses Android API 36, x86_64, software graphics and enabled audio output.

I reran `integration_test/model_test.dart` on this emulator and it passed.
Both the native model output and the photo decode, resize and inference path matched the reference mask at 100% pixel agreement.
The photo invocation reported 598 ms for tensor input and model inference; this is an emulator diagnostic, not physical-phone performance.
This check does not establish accuracy on new local photographs.

I then installed the saved build-2 APK and launched its normal app entry point.
Android reported `com.pathclear.pathclear/.MainActivity` as the foreground activity with version code 2 and version name 1.0.0.
The inspected startup logs contained no fatal or unhandled Flutter exceptions.
I left the emulator running for interactive testing.

Microphone recognition, audible feedback and the replacement ESP32 camera still require hands-on verification.

## Build 3 - eyewear workflow, 2026-10-01

I replaced the five-tab layout with Home, Device and Settings, and moved the technical tools into Diagnostics.
I added audio-route checks, explicit listening confirmation, adjustable speech, optional dark appearance and an Android foreground service for the external-camera session.
I kept activation tap-to-speak because I have not selected a physical button or wake phrase.

| Check | Result |
| --- | --- |
| Flutter static analysis | No issues |
| Unit, controller and widget suite | 29 tests passed |
| Accessibility widget checks | Light and dark at 180% text size; labeled controls, Android touch targets and no layout overflow |
| Native Android integration suite | 2 tests passed on PathClear_API_36 |
| Missing eyewear audio route | Rejected when the diagnostic phone override was off |
| Explicit phone test audio | Native TTS synthesis, selected-route verification and playback completion passed |
| Background stream processing | Results increased from 1 to 5 while Android Bluetooth settings covered the app for 20 seconds |
| Native service stop | Processing stopped and remained stopped during the subsequent observation |
| Native reference mask | 100% pixel agreement |
| Normal Android APK | Compiled successfully; version code 3, version name 1.0.0 |
| Packaged baseline model | SHA-256 unchanged |

I used a loopback JPEG stream and the real Android TFLite runtime for the background test.
I pre-granted notification permission on the test emulator to run that test unattended.
The normal app requests this permission when starting a session.
This test does not verify a physical ESP32, Bluetooth headset, microphone recognition or a locked physical phone.
The audio completion check also does not establish what a person heard through an actual temple speaker.

I reviewed rendered Home, Device and Settings previews for spacing, icons and readable text.
These previews use simulated disconnected devices; they are not screenshots of a connected eyewear unit.
I still need physical-phone TalkBack testing, long screen-off sessions, route-loss checks on the selected Bluetooth module, complete camera-to-feedback latency measurements and usability sessions with blind or low-vision participants.

I built the normal application after the integration tests so the saved APK uses the production app entry point.
The review artifact is `artifacts/PathClear-1.0.0-build3-debug.apk` (202,593,646 bytes).
Its SHA-256 is `e1ddb3d2f30f5e2a95d3e729f99fb356e70ae63ae920cd303224147171e00c3b`.
It contains ARM32, ARM64 and x86_64 debug binaries.
I verified that location permissions are absent from its packaged manifest.
The packaged model SHA-256 remains `7da27f10d6d3c3909826860cae1fac93d8c6007656b10bf1f0ba5ba3bc595d48`.

I keep the build-2 APK as a separate artifact.
I installed build 3 and launched its normal entry point on the visible PathClear_API_36 emulator.
Android confirmed version code 3 and MainActivity as the resumed activity; the inspected startup logs contained no fatal or unhandled Flutter exceptions.
I left the emulator open, with its desktop shortcut available for later use.
For emulator audio testing, I enable Settings → Diagnostics & testing → Phone audio for testing, then return to Device to play and confirm the audio check.

## TalkBack status announcements - 2026-12-09

On the `pixel` emulator (API 35, TalkBack 15.0), with TalkBack's verbose log on, a throwaway entrypoint played each status event 9 s apart, and I read TalkBack's speech from logcat.
Each event was spoken once, with the card's text: battery low at 20 % (twice: first drop, then 25 % → 20 %), glasses disconnected, glasses reconnected, processing mode changed, demo guidance started, demo guidance stopped, and a save error.
Battery at 21 %, 15 % and 25 % was silent, and TalkBack spoke no individual demo guidance message.
A newly inserted message card was announced as well as a changed one, so the card is not kept mounted with empty text.
Not covered: tab switching and overlap with the glasses' own speech; the widget tests cover tab switching.

## Wearer narration and connection recovery - 2026-12-26

I ran all 118 Flutter tests and Flutter analysis passed without issues.
I used simulated device events to check permission recovery, missing battery data, and cancellation after Bluetooth loss.
I checked the English and Filipino labels, numbered prompts and the single accessible heading for each setup step.

I verified the APK signature and installed the trial build on a Pixel 7 emulator running Android API 36 with TalkBack 16 enabled.
The SHA-256 of `artifacts/accessible-companion/PathClear-Accessible-Test.apk` was `c5d23a54dee4db470ee6ec2ce1b86025f9a72c86fe10e3175f23833ce36cde0e`.
I dismissed the Nearby devices prompt and used Tab to reach **Read status aloud**.
I pressed Enter to start narration, then pressed Enter again without moving focus.
The label changed to **Stop reading** and back, and Android logged the release of the speech player.

The emulator ran without audio output.
I still need to check the following on a physical phone with the wearer seated and the glasses nearby.

- [ ] I can find and stop narration with TalkBack swipes and a double tap, without looking at the screen.
- [ ] I can hear and understand both offline voices and distinguish phone narration from the glasses speaker.
- [ ] I can recover from denied Nearby devices permission and connect to the intended glasses.
- [ ] I can distinguish a lost camera stream from a Bluetooth disconnect and stop phone alerts from each tab.
