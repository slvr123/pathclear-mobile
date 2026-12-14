# Eyewear app - build 3

> Historical: this describes build 3 of the camera experiment (`mobile/lib/experimental_main.dart`), not the current companion app or `firmware/`.

I confirmed a temple speaker for speech output, with bone conduction as an optional speech-only variant.
I am using a separate Bluetooth audio device as the proposed Thesis 1 connection.
I have not selected a physical button or a wake-word implementation.

## Daily use

1. I open Device and save the eyewear camera's private Wi-Fi stream address.
2. I pair the temple audio device in Android Bluetooth settings.
3. I return to PathClear, refresh audio, play the audio check and confirm that I heard it through the intended output.
4. I return Home and choose Start PathClear.
5. I allow session notifications so Pause, Repeat and Mute remain available outside the app.

Home separates camera status, audio readiness and analysis state.
Changing tabs does not end a session.
Pause stops capture and the Android foreground service; Resume obtains a fresh camera frame before restarting.
End session also clears the camera connection preview.
The app does not resume automatically after an interruption.

## Voice and audio

I expose Start PathClear, Pause, Resume, Repeat, Describe the scene, Connection status, Mute, Voice on and Help as exact short English commands.
Each command still needs an explicit tap on Voice command.
There is no always-listening microphone, wake phrase or implemented eyewear-button transport.
A Bluetooth speaker alone does not provide microphone input.
I enabled the speech plugin's Bluetooth support, but the microphone path and offline recognition must be verified with the selected headset and Android phone.

Flutter requests speech from a native Android bridge on the phone.
The bridge selects an installed offline English TTS voice, synthesizes a temporary file and plays it using a preferred Bluetooth output.
Playback begins muted until Android reports the selected route, then restarts the phrase audibly.
Missing output, zero media volume, failed synthesis, route changes and lost audio focus produce explicit failures.
Temporary speech files are removed after completion or cancellation.
The physical Bluetooth route still needs testing with real hardware.

Audio confirmation is not persisted across an app-process restart or output change.
I provide Phone audio for testing under Diagnostics; this is an explicit temporary override and is not the normal eyewear output.
Speech speed, automatic summaries, voice feedback and dark appearance are saved locally.
Automatic summaries are suppressed during microphone use and, by default, while Android touch exploration is enabled.
The TalkBack setting reduces overlap but does not establish that all audio-focus interactions have been tested on hardware.

## Background sessions

I retain the Flutter engine independently of the Android activity and run a connected-device/media-playback foreground service during an active eyewear session.
The service holds a bounded CPU wake lock, requires periodic successful-analysis heartbeats and supplies Pause, Repeat and Mute notification actions.
Removing the app task stops the service.
The service does not restart itself after a process termination.
The phone-camera diagnostic remains foreground-only; the background session uses the external ESP32 stream.

I reject camera results received more than 15 seconds before processing finishes and interrupt a session whose received frame becomes that old.
This is a prototype timeout, not a validated walking-warning latency requirement.
The firmware does not provide camera-capture timestamps, so displayed age starts at phone receipt.
I must measure full camera-to-feedback delay, long screen-off sessions, battery behavior and Wi-Fi/Bluetooth coexistence on the selected phone.

## Scope and diagnostics

I use three primary screens: Home, Device, and Settings.
I moved model verification, class overlays, image-area percentages, photo/phone-camera tools and recent-result history into Diagnostics.
Opening Diagnostics pauses the eyewear session.
I removed the standalone location screen, location permissions and unused location dependency.
Name entry is optional in Settings; no account is required.

I retained the epoch-16 model and its seven active classes unchanged.
The three largest predicted categories form a brief image description, not an obstruction-priority or distance estimate.
Face recognition, ToF/ultrasonic integration, battery telemetry, route guidance, stairs, crosswalks and uneven-pavement detection are not exposed as working features.

## Review checks

I test canceled connections, delayed service starts, audio changes during inference, stale input rejection, TalkBack summary suppression and exact voice-command dispatch.
I check the three screens at 180% text size in light and dark appearance, including Android touch targets and labeled controls.
I use an Android integration test with a loopback MJPEG server and the actual TFLite runtime to separate software verification from the unavailable physical ESP32 camera.
The saved results and APK identity belong in the [verification log](../app/verification-log.md) after the final build.

I still need blind and low-vision participants to evaluate setup, pausing, repeating feedback and recovering from a disconnection without sighted assistance.
