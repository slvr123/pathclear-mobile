# Voice and ESP32 stream - build 2

> Historical: this describes build 2 of the camera experiment (`mobile/lib/experimental_main.dart`) and the earlier ESP32-CAM firmware, not the current companion app or `firmware/`.

I made ESP32 streaming the default camera input after confirming that the earlier hardware used `/stream`.
I kept the frozen epoch-16 TFLite export with seven active classes: Road, Sidewalk, Person, Vehicle, Boundary, Obstacle and Vegetation.
I did not retrain the model or enable the three classes awaiting local data.

## Start voice control

1. I install the updated Android APK and enable the visible **Voice feedback** switch.
2. I tap **Voice command** and allow microphone access when Android asks.
3. I say one short English command, then wait for the action or spoken result.
4. I tap Voice command again for the next command.

| Command | Action |
| --- | --- |
| Connect camera | Open Camera and connect to the saved ESP32 stream |
| Use phone camera | Switch to the phone camera |
| Analyze frame | Analyze one frame, connecting first if necessary |
| Start analysis | Repeat frame analysis until stopped |
| Stop camera / Stop analysis | Stop analysis and disconnect the camera |
| Read result | Read the latest result with its source and age |
| Check model | Run the bundled reference-mask check |
| Home / Camera / Activity / Settings / Location | Open that screen |
| Voice on / Enable voice feedback | Enable spoken output |
| Mute / Voice off | Disable spoken output |
| Help | Read the command examples |

I only execute final recognition results that match a supported command.
Partial results, duplicate callbacks, unknown phrases and callbacks from canceled sessions do not trigger actions.
The microphone listens for a short session, not continuously in the background.
I stop TTS before listening so the recognizer does not hear the app's own ongoing speech.

## Feedback

I announce camera connection success only after a JPEG frame arrives.
I announce connection failures and disconnected streams.
I speak new analysis results automatically when feedback is enabled and the microphone is not active.
Automatic announcements are at least eight seconds apart, and an unchanged summary is not repeated for thirty seconds.
**Speak result** and **Read result** remain available for an explicit repeat.
The feedback describes scene categories; it does not claim obstacle distance, a safe route or a detected crosswalk.

## Replacement ESP32 setup

I save the full URL shown by the new firmware, such as `http://192.168.1.100:81/stream`, in Profile.
This address is an example, not a discovered camera address.
The inspected firmware runs its control server on port 80 and its stream server on the next port, normally 81.
If the replacement firmware uses a different port, I enter that exact port.
Phone and ESP32 must be able to reach each other on the local Wi-Fi network.
Explicit `/capture` URLs still work for snapshot firmware.

The app extracts one JPEG from each MJPEG response and closes the response before inference.
Repeated analysis starts fresh requests so it does not accumulate older video frames while the model is busy.
The preview shows sampled frames, not a full-frame-rate video player.
The app rejects redirects, non-image responses, oversized data, truncated frames and five-second timeouts.

## Device checks that remain

I need to test microphone recognition and audible TTS on the intended Android phone.
The app requests on-device English recognition, but the actual recognizer and offline language availability depend on Android and the installed speech service.
I need to verify airplane-mode recognition on that phone rather than assume it is offline.
I can use touch controls if recognition is unavailable or permission is denied.

The original ESP32 camera is broken and its replacement is on order, so I cannot yet verify this build against that physical camera.
I tested the HTTP and MJPEG handling with a local loopback test server instead.
ToF distance and walking guidance are still separate pending work.
