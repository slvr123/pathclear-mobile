# Android baseline handoff

> Historical: this describes the first Android baseline of the camera experiment, not the current companion app or the glasses firmware in `firmware/`.
> The later three-screen workflow and temple-audio connection are in [the build-3 eyewear guide](build-3-eyewear.md).

## Architecture decision

I confirmed Android as the intended platform during the app review.
Codex proposed Flutter to provide an editable Android application and native offline TFLite integration.
The original React bundle remains unchanged in `prototype/`; this is a new Android implementation, not a recovery of the missing React source.

I separate widgets, application state, device services and the model contract so that a camera or model change does not require rewriting the screens.
The controller accepts replaceable service implementations for testing.

## Model contract

I am using the frozen epoch-16 float32 export.
Its SHA-256 is `7da27f10d6d3c3909826860cae1fac93d8c6007656b10bf1f0ba5ba3bc595d48`.
Input is RGB float32 `[1,512,1024,3]`, divided by 255 after half-pixel bilinear resizing.
EXIF orientation is applied before resizing.
I preserve the export's direct resize geometry, including stretching non-2:1 images; changing to letterboxing needs a separately verified model-interface revision.
Output is float32 `[1,512,1024,10]` logits, decoded by argmax.
I check that the three inactive channels retain the export's `-1e9` gate.

| ID | Category | Epoch-16 status |
| --- | --- | --- |
| 0 | Road | Active |
| 1 | Sidewalk | Active |
| 2 | Person | Active |
| 3 | Vehicle | Active |
| 4 | Boundary | Active |
| 5 | Obstacle | Active |
| 6 | Vegetation | Active |
| 7 | Stairs | Inactive until local training |
| 8 | Crosswalk | Inactive until local training |
| 9 | Uneven Pavement | Inactive until local training |

I do not interpret a class area percentage as confidence, distance or walking safety.
The reference-mask agreement checks conversion/integration consistency; it is not accuracy on Philippine scenes.
The reference fixtures come from the existing Cityscapes export and are development test assets.
Before distributing the app publicly, I need to review dataset redistribution terms and replace the bundled reference photograph if necessary.

## Frame and device handling

I run one interpreter in a worker isolate so image decoding and inference do not block the interface.
Repeated analysis samples one JPEG from the MJPEG stream, closes that response, waits for processing, then waits one second before requesting a fresh frame.
This bounds the queue but is not a real-time FPS guarantee.
Pausing or ending the eyewear session invalidates pending results and closes the camera connection.
The eyewear session continues across tabs and while the Android activity is backgrounded, using an explicit foreground service.
Opening Diagnostics pauses that session; the separate phone-camera diagnostic stops when its screen is closed or backgrounded.
An interrupted eyewear session requires an explicit restart.
The overlay is always shown on its analyzed frame, separate from the phone-camera preview.

I use the firmware's `/stream` MJPEG endpoint by default, and I also accept explicit `/capture` JPEG URLs.
A bare private IPv4 base URL selects `/stream` on port 81 unless a port was supplied.
I verify the connection by receiving a frame before announcing it as connected.
Android cleartext HTTP is enabled for compatibility with this local firmware; the app transport rejects public addresses, credentials, arbitrary paths and redirects.
I have not connected a ToF HTTP endpoint because the inspected firmware only prints distance over serial.

I store profile settings and the latest 100 analysis summaries locally.
I do not store photos in activity history or upload them to a backend.
A gallery picker interrupted by Android process termination must be retried; there is no background photo job.
Spoken output uses the installed Android TTS engine; offline speech availability depends on its installed voice data.

## Next device checkpoints

- I need to run the reference check on the intended physical Android phone.
- I need to compare known photos against the desktop overlays, especially portrait images and EXIF rotations.
- I need to measure complete capture-to-result latency, thermal behavior and battery use on that phone.
- I need to verify permission denial, retry, background/resume, camera rotation and screen-reader navigation on the phone.
- I need to test the actual ESP32 address, disconnected Wi-Fi and delayed frames.
- I need to agree a timestamped ToF transport contract before adding distance displays or sensor association.
- I need local labeled data and evaluation before activating the three pending classes or producing walking guidance.

I have not added a backend, facial authentication, route provider or collision prediction.
I added short English speech commands through Android recognition and automatic TTS feedback in build 2.

Android camera plugins can create temporary capture files in app cache even though I do not add photographs to activity history.
I still need to verify cache retention and cleanup on the target phone before promising that captured files are never retained on disk.
