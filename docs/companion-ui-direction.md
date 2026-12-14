# Companion interface direction

I simplified the companion on 2026-10-03 after finding the initial interface too wordy and too focused on implementation details.
I used the six references shared in this conversation, particularly the Sony device view, as direction for hierarchy and spacing.
I also reviewed the control organization documented for [Sony Sound Connect](https://www.sony.com/electronics/support/articles/00399613), [Bose Connect](https://www.bose.com/apps/bose-connect), and [Nothing X](https://support.nothing.tech/hc/en-us/articles/7455071277969-What-can-I-do-with-the-Nothing-X-app).
I adapted the idea of a recognizable device, a short status summary, and direct controls without copying their branding or layouts.

I use a neutral surface, a restrained blue accent, and an original vector illustration of glasses.
The illustration represents the product category rather than the final physical enclosure.
Home shows connection, battery, one start/pause action, and routes to mode, guidance, and device status.
I retain four labeled tabs so navigation remains discoverable.
I keep detailed explanations, demo scenarios, and advanced preferences one step deeper.
I preserve manual processing choices and recommend phone processing when connected.
I keep simulated status visibly labeled and retain system text scaling, screen-reader labels, and large tap targets.

## Phone-camera testing

I keep phone-camera segmentation as a permanent diagnostic option under Settings, alongside image selection.
I reuse the existing camera capture and serialized inference loop with a phone-only view and session-local history.
I pause companion demo guidance before opening either test tool.
I stop camera capture when the page closes or the app backgrounds, and discard unfinished results when capture stops.
The camera screen supports one frame or repeated analysis with no frame backlog.
The phone viewpoint differs from glasses, and camera segmentation does not provide measured ToF distance.
I retain the unchanged seven-active-category model and its existing preprocessing.

## Joining a phone hotspot

I turn on a 2.4 GHz phone hotspot and note its network name and password.
I configure the camera firmware's `ssid` and `password` variables with those values and flash the board.
The existing `CameraWebServerWithTOF` sketch calls `WiFi.begin(ssid, password)` at startup, waits for a connection, and prints `WiFi.localIP()` to Serial Monitor.
I use the resulting address in the experimental camera app, normally `http://<camera-ip>:81/stream` for this camera-server transport.
I leave the hotspot running while testing and recheck the assigned IP after reconnects.
Changing credentials currently requires a firmware update; I have not built an in-app provisioning flow.
I avoid putting real network credentials into screenshots, documentation, or Git commits.
The current firmware waits indefinitely if it cannot join, so incorrect credentials or an unavailable hotspot require correction before the camera server starts.
I still need to verify the actual phone's hotspot behavior without internet and the board's reconnect behavior.

## Verification

I passed all 78 Flutter tests and clean static analysis after this change.
The 320-pixel guideline matrix in `test/companion_widget_test.dart` runs `labeledTapTargetGuideline`, `androidTapTargetGuideline` and `MinimumTextContrastGuidelineAAA` on every scroll step of Home, Guidance, Device, Settings, Device information and Processing mode, in four themes (light, dark, high-contrast light, high-contrast dark) at 1x, 2x and 3x text scale: 12 tests.
At 1x and 2x any failure fails the suite.
At 3x the checks still run, but only print what fails: ADR 0004 requires text resize to 2x and treats 3x as best effort.
A separate test guards that every navigation tab's selected icon differs from its unselected icon, so the selected tab never relies on colour alone.
The manual evidence (TalkBack, font scale, Remove animations, high-contrast text and Accessibility Scanner, per screen) is the blank [accessibility checklist](accessibility-checklist.md); its results go in `android-verification.md` when it is run.
The full companion workflow caught expansion panels closing when a status notice appeared; I retained panel state using stable page-storage keys and reran the workflow successfully.
I rendered and inspected Home, Guidance, Device, and Settings with real fonts.
I launched the Android app, opened the new camera entry, granted camera permission, and received a segmentation result from an emulator camera frame.
I also started repeated analysis and inspected a fresh updated overlay.
After backgrounding, Android's camera service reported no active camera clients, confirming camera release.
The emulator verifies software flow, not physical-phone image quality, latency, model accuracy, or walking usability.

## WCAG 2.2 AA

I describe the companion as "self-assessed against WCAG 2.2 AA using the WCAG2ICT mapping", plus three AAA criteria: 1.4.6 (7:1 text contrast), 2.5.5 (44-pixel targets, which the 48 dp targets already meet) and 2.3.3 (the device-panel entrance honours Remove animations).
It is not a formal conformance claim; [ADR 0004](adr/0004-wcag-22-aa-self-assessed-target.md) records the target, scope and accepted exceptions.
The scope is what `main.dart` launches: the welcome screen, app bar, navigation bar, Home, Guidance preferences, Device (with Device information), Settings and Processing mode.
I treat this as a compliance pass: the look described under "Visual refinement" stays, and only what failed changed.

I hold all text to 7:1 against its background, or 4.5:1 for large text.
I require 3:1 only where a border is the sole cue for a control: outlined buttons, the unselected switch and the unselected radio.
The seed outline already gives those at least 4.2:1 in light and dark; no test checks it, so the checklist and Accessibility Scanner do.
Card and navigation-bar borders are decoration, so they stay soft.
The selected tab uses a filled icon in addition to its indicator colour.
I add high-contrast light and dark themes that Android selects from its own high-contrast setting, which Flutter reports on API 34 and later; there is no in-app switch.

I announce status changes politely in the message card on every tab, with separate live regions for the notice and the error so a new notice is heard while an error stays shown.
The notices include glasses disconnected or reconnected, processing-mode changes, guidance started, stopped or paused, battery at 20 percent or below (once per drop), and action results; errors include failed status reads and failed device actions.
I never mirror individual obstacle alerts into TalkBack, because the glasses already speak them.

The automated evidence is the guideline matrix in `test/companion_widget_test.dart`, described under "Verification".
The manual evidence is the [accessibility checklist](accessibility-checklist.md).

## Visual refinement

I kept the established Home layout and refined its presentation after reviewing [gskinner's Flutter Vignettes](https://flutter.gskinner.com/vignettes/) and the supplied [Dribbble Flutter gallery](https://dribbble.com/search/flutter-app).
I prefer the earlier, simpler glasses illustration and have restored it.
I want the references to guide the interface's spacing, typography, controls, and navigation while keeping that illustration.
I group the illustration, device name, connection, and battery into a softly shaded panel.
I use a restrained slate-blue accent, consistent icon backgrounds, finer text hierarchy, and an inset navigation bar.
I retain the same actions and labels so this pass changes presentation without introducing additional setup steps.
The device panel has a short, one-time entrance transition that is disabled for reduced-motion or accessible-navigation preferences.
Connection and battery have separate screen-reader descriptions, and simulated data remains labeled.
I inspected rendered light and dark screens, passed all 62 existing Flutter tests including 320-pixel layouts at up to 3x text size, and obtained clean static analysis.
