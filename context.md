# context.md — PathClear firmware and mobile app

Working context for Claude Code. Scope: **the glasses firmware and the Android (Flutter) app only**, both owned and built solely by Angel Dominic P. Lopez (GitHub `domnclp`).
Last compiled: 14 Dec 2026.

---

## 1. The product in one paragraph

PathClear is a pair of smart glasses for visually impaired individuals, paired with an Android phone. The glasses carry a camera, a time-of-flight (ToF) distance sensor and a small speaker. The phone runs two TensorFlow Lite models on the camera stream — **Fast-SCNN** (semantic segmentation) and **FOMO** (centroid object detection) — fuses them with the distance readings, and makes the glasses speak short pre-recorded alerts. If the phone link drops, the glasses keep alerting on their own from the distance sensor (**standalone mode**). PathClear supplements the white cane: it reports hazards ahead; it does not navigate, plan routes, or tell the user to cross a street.

Terminology in any user-facing text: "persons with visual impairment" / "visually impaired individuals".

---

## 2. How to work with me

- **Windows**, PowerShell, VS Code. Give commands I can paste into PowerShell. Keep CRLF line endings where the repo uses them.
- Coding tasks: short and direct. Concept questions: explain from zero, define each technical term on first use, one concrete example per point.
- Take checklists **one item at a time** and confirm each step.
- **Ask before every commit and push**, and before installing system-level software.
- Never state a measured number (latency, FPS, current draw, range, accuracy) that has not been measured. Write "not yet measured".
- When code is written but not compiled, flashed, or run, say so.
- Items in §12 (Unresolved) are mine to decide: implement them behind a config value and ask me, rather than choosing.

---

## 3. Where the code lives

| Component | Location | Status |
|---|---|---|
| Flutter app | `github.com/slvr123/pathclear-mobile` (I have collaborator access as `domnclp`) | Existing app; the new modules below are not merged yet |
| App add-on modules | `lib/pathclear/` + `test/fusion_engine_test.dart` | Written 14 Dec 2026, **never compiled or run** |
| Glasses firmware | `firmware/` Arduino sketch, **v0.2.0** | Syntax-checked against ESP32 Arduino core 3.3.9, **never flashed** |
| Trained models | `C:\Users\ALLAN\dev\PathClear-Model-Pipeline` (`main` = Fast-SCNN, `tinyml` = FOMO) | Source of the `.tflite` files and of `configs/pathclear_classes.yaml` |

---

## 4. System architecture

### 4.1 Two operating modes

| | Phone-connected mode (primary) | Standalone mode (fallback) |
|---|---|---|
| Links | Wi-Fi: camera MJPEG stream, glasses → phone. BLE: distance up; phrase IDs, threshold, hotspot details, heartbeat down | none |
| Who decides alerts | Phone: Fast-SCNN + FOMO + fusion engine | Glasses: ToF distance only (current build) |
| What is reported | Object class, distance, direction, walkable ground, clear side, crosswalk position, stairs, uneven pavement, road | "Obstacle ahead" |

Mode rules (fixed requirements):
- **Boot in standalone.** Enter phone mode only when Wi-Fi **and** BLE are up **and** the app heartbeat arrives.
- **Link loss** on either link → standalone within **3 s**. Restore → phone mode within 3 s. No oscillation over 10 repeated transitions.
- **Every mode change is announced** by voice.
- On a mode change, drop every pending alert: nothing decided before the switch is spoken after it.
- **Degrade, don't fail:** stale or missing vision falls back to the distance alert.

### 4.2 Capability tiers (the 3-arm ablation)
1. `tofOnly` — distance, no identity.
2. `tofFomo` — distance + object identity + coarse direction.
3. `full` — + Fast-SCNN ground understanding (walkable surface, crosswalk, stairs, uneven pavement, road).

### 4.3 Audio design
- Clips are **pre-recorded WAVs stored in glasses flash** (LittleFS, `/clips/NNN.wav`, 16-bit PCM mono 16 kHz). The phone sends only a **1-byte phrase ID** over BLE. Streaming speech over BLE beside the Wi-Fi stream is infeasible — keep this design.
- Output path: I²S → **MAX98357A** class-D amplifier → 8 Ω 1 W 20 mm speaker.
- Feedback is **audio only**; haptics are out of scope.

### 4.4 Privacy
Frames live in memory only: never written to disk, never uploaded, no cloud calls. In standalone they never leave the glasses.

---

## 5. Alert rules (the fusion engine and the firmware must both enforce these)

- Speak only on **entry** into a hazard, inside the walking corridor ahead. Never repeat while the hazard persists.
- Fixed **suppression interval** after each utterance (app default 2.5 s, firmware 3 s). A hazard that starts during it waits, and is dropped if it ends first.
- **User-adjustable alert distance** 300–3500 mm, default 1500, stored on the glasses so it also applies in standalone.
- Pedestrians alert only when they **fully block** the path.
- Crosswalks: presence and position only ("ahead / to the left / to the right"). Never an instruction to cross, never signal state, never "safe".
- **Stale data never produces an alert.**
- If standalone sensing fails, speak phrase 4 "PathClear cannot provide alerts."
- Output never implies the path is safe: absence of alerts is not absence of hazards.
- Priority when several wait: proximity > stairs > road > uneven pavement > crosswalk.

---

## 6. Hardware the firmware targets

**Board: Seeed XIAO ESP32S3 Sense** (camera on the Sense expansion board). This replaces the AI-Thinker ESP32-CAM described in older documents; use the XIAO pins below, not the ESP32-CAM pin notes (GPIO4/13 I²C, GPIO25/26).

Parts available: XIAO ESP32S3 Sense + camera, VL53L1X ToF, MAX98357A, 20 mm 8 Ω 1 W speaker, 14500 Li-ion 3.7 V cell, 1000 µF 10 V capacitor, power bank, Android phone.
Not available yet: BH1750 light sensor, 850 nm IR illuminator, second ToF, 14500 holder.

### Power stages
- **Now — power bank over USB-C.** Amp VIN on the **VUSB (5V)** pin, about 1.4 W max into 8 Ω.
- **Later — 14500 cell** on the BAT pads under the board (negative = pad nearer USB). Amp VIN moves to **3V3** because VUSB is dead on battery; audio drops to about 0.6 W. On-board charging is only ~50 mA. Use a protected cell.

### Pin map (matches `config.h`)

| Signal | XIAO pin | GPIO |
|---|---|---|
| VL53L1X SDA / SCL | D4 / D5 | 5 / 6 |
| VL53L1X VIN / GND | 3V3 / GND | — |
| MAX98357A LRC / BCLK / DIN | D0 / D1 / D3 | 1 / 2 / 4 |
| MAX98357A VIN / GND | VUSB (power bank) or 3V3 (battery) / GND | — |
| 1000 µF capacitor | + to amp VIN, − to amp GND | — |
| Camera (ribbon) | XCLK 10, SIOD 40, SIOC 39, Y9 48, Y8 11, Y7 12, Y6 14, Y5 16, Y4 18, Y3 17, Y2 15, VSYNC 38, HREF 47, PCLK 13, PWDN/RESET −1 | — |

Reserved: **D2 / GPIO3** (strapping pin), **D8–D10 / GPIO7–9** (Sense SD card). Unconnected: VL53L1X XSHUT and GPIO1, MAX98357A GAIN and SD. A second VL53L1X needs XSHUT on a free GPIO to assign a new I²C address.

---

## 7. Firmware (v0.2.0)

### Build
Arduino IDE or arduino-cli. Board `XIAO_ESP32S3` · PSRAM **OPI PSRAM** · USB CDC On Boot **Enabled** · Partition **Default with spiffs (3MB APP/1.5MB SPIFFS)** · esp32 core **3.3.x** (checked against 3.3.9; 4.0.0 untested). FQBN: `esp32:esp32:XIAO_ESP32S3:PSRAM=opi`. Library: **VL53L1X by Pololu**. If the port is missing, hold **B (boot)** while plugging in; use a data-capable USB-C cable.

### Files
| File | Role |
|---|---|
| `firmware.ino` | Setup, main loop, mode manager, standalone alert, threshold persistence, serial commands, `FW_VERSION` |
| `config.h` | Every tunable, pin, UUID and phrase ID — **protocol source of truth** |
| `modules.h` | Shared declarations |
| `audio.cpp` | LittleFS WAV player on I²S, FreeRTOS queue/task on core 1, volume scaling, stereo→mono, beep fallback for missing clips |
| `tof.cpp` | VL53L1X: long mode, 33 ms budget, 10 Hz continuous, auto-retry every 5 s on failure |
| `ble_link.cpp` | BLE server, characteristics, heartbeat timestamp, threshold and hotspot hand-off to the loop |
| `net_cam.cpp` | Camera init (PSRAM, 2 frame buffers, `GRAB_LATEST`), Wi-Fi STA/SoftAP, HTTP servers on :80 and :81, OTA |
| `clips/001–016.wav` | Computer-voice placeholders |
| `upload_clips.bat` | Uploads every clip to `http://<ip>/clip?id=N` |

### Behaviour
- CPU **80 MHz** (no on-board model yet; raise to 240 MHz when standalone FOMO is added).
- Camera: JPEG **SVGA 800×600**, quality 12, max 10 FPS. Falls back to QVGA if PSRAM is missing.
- Wi-Fi: STA mode joins the phone hotspot (**2.4 GHz only**); credentials come over BLE and live in Preferences namespace `wifi`. `WIFI_USE_SOFTAP 1` makes the glasses host their own network at 192.168.4.1. Modem sleep on (needed with BLE).
- Mode switch hold times: 1 s up, 1 s down; heartbeat timeout 2 s → standalone about 3 s after the heartbeat stops.
- `PHONE_HEARTBEAT_REQUIRED 1` by default. Set 0 only for bench tests with nRF Connect.
- Standalone alert: 3 consecutive readings under threshold, re-arm past threshold + 250 mm, 3 s suppression.
- Threshold stored in Preferences namespace `pathclear`, key `thr`.
- During OTA everything else pauses.
- Serial (115200): `s` status · `p<N>` play phrase · `t<mm>` set threshold.

### Bench test order
1 board alone (`s`) → 2 audio (`p3`, beeps) → 3 ToF (hand at 50 cm, one alert) → 4 Wi-Fi + camera (`:81/stream`) → 5 upload clips (`upload_clips.bat <ip>`) → 6 BLE notify in nRF Connect → 7 phone mode announced → 8 write phrase `05` → 9 link loss, time it against 3 s → 10 threshold survives power-cycle.

### Firmware backlog
- Standalone **FOMO** on the ESP32-S3 (INT8, TFLite Micro, 240 MHz) → tier 2 in standalone; budget is 1.11 s per frame.
- **BH1750** + **IR illuminator** day/night switching (pins not yet assigned).
- Second VL53L1X with XSHUT address assignment.
- Battery stage: battery-voltage reading, low-battery phrase, power configs C0–C4 (80 MHz, reduced TX power, adaptive 1–5 FPS from ToF distance). Target: runtime ≥ 4 h, ≥ 50% lower average current than baseline.
- Real recorded voice clips; change `OTA_TOKEN` before any user testing; stream currently has no auth.

---

## 8. Glasses ↔ phone protocol

Source of truth: firmware `config.h`. Dart mirror: `lib/pathclear/glasses_protocol.dart`. Change both together and bump `FW_VERSION`.

### BLE
Device name `PathClear` · service `7a1c0001-5f3e-4c8b-9d2a-70617468636c` · MTU requested 185.

| Characteristic | UUID | Props | Payload |
|---|---|---|---|
| Distance | `7a1c0002-5f3e-4c8b-9d2a-70617468636c` | read, notify | uint16 LE mm; `0xFFFF` = invalid |
| Phrase ID | `7a1c0003-5f3e-4c8b-9d2a-70617468636c` | write, write-no-response | 1 byte; `0` = heartbeat (silent), every 500 ms |
| Threshold | `7a1c0004-5f3e-4c8b-9d2a-70617468636c` | read, write | uint16 LE mm, clamped 300–3500, saved |
| Status | `7a1c0005-5f3e-4c8b-9d2a-70617468636c` | read, notify | `mode=phone;ip=192.168.43.57;wifi=up;ssid=MyPhone;tof=ok;thr=1500;fw=0.2.0` |
| Hotspot | `7a1c0006-5f3e-4c8b-9d2a-70617468636c` | write | UTF-8 `ssid\npassword` (SSID ≤ 32, password ≤ 64, no `;` in SSID) |

### HTTP on the glasses
| Endpoint | Purpose |
|---|---|
| `GET :81/stream` | MJPEG stream (own server so it never blocks the rest) |
| `GET /capture` | Single JPEG |
| `GET /clips` | List clips + free flash |
| `GET /play?id=N` | Play a clip |
| `POST /clip?id=N` | Upload a WAV as `/clips/NNN.wav` |
| `POST /update` | OTA: body = `firmware.ino.bin`, header `X-OTA-Token: <OTA_TOKEN>` |

### Phrase IDs
1–4 are used by the firmware. 5–16 are my working list, not final.

| ID | Phrase | ID | Phrase |
|---|---|---|---|
| 0 | heartbeat (silent) | 9 | Uneven pavement ahead |
| 1 | Standalone mode | 10 | Obstacle on the left |
| 2 | Phone connected mode | 11 | Obstacle on the right |
| 3 | Obstacle ahead | 12 | Path clear on the left |
| 4 | PathClear cannot provide alerts | 13 | Path clear on the right |
| 5 | Person ahead | 14 | Crosswalk to the left |
| 6 | Vehicle ahead | 15 | Crosswalk to the right |
| 7 | Stairs ahead | 16 | Road ahead |
| 8 | Crosswalk ahead | | |

Convert a recording: `ffmpeg -i in.m4a -ar 16000 -ac 1 -c:a pcm_s16le 014.wav`.

---

## 9. Mobile app

### 9.1 Modules (`lib/pathclear/`, Dart 3)

| File | Role |
|---|---|
| `glasses_protocol.dart` | UUIDs, `Phrase`, `GlassesStatus.parse`, `TofSample.fromBytes`, `HotspotCredentials` |
| `glasses_link.dart` | `flutter_blue_plus`: connect to remembered `remoteId`, else scan by service UUID (nearest RSSI), auto-reconnect loop, 500 ms heartbeat (toggle via `heartbeatEnabled`), `speak()`, `setThreshold()`, `sendHotspot()` |
| `mjpeg_stream.dart` | `dart:io` MJPEG reader, splits on FF D8 / FF D9, drops frames > 1 MB, reconnects, follows IP changes |
| `pathclear_controller.dart` | Glue: status → start stream at the glasses IP → frames to `PerceptionModel` (drops frames while busy) → `FusionEngine` → phrase IDs back to the glasses. Speaks only in phone mode. Stops the heartbeat when vision stalls > 1.5 s so the glasses take over. Resends hotspot details every 20 s while Wi-Fi is down |
| `fusion/perception.dart` | `ObjClass`, `Detection` (0..1 centroids), `SegClass`, `Regions`, `SegSummary.fromMask`, `PerceptionFrame` |
| `fusion/fusion_engine.dart` | Rules from §5, `Tier`, `FusionConfig`, `Alert` with reason string, `FusionStats` |
| `test/fusion_engine_test.dart` | 25 unit tests (uses `flutter_test`) |

### 9.2 Fusion logic
**Proximity** (each ToF sample, 10 Hz): 3 in-range samples = entry (counted as `tofOnlyEntries`). No fresh vision (> 0.7 s old, or tier `tofOnly`) → "Obstacle ahead". Otherwise the best FOMO detection in the centre third (score ≥ 0.70; Vehicle > Person > Obstacle) names it. Rejected as a false alarm when **nothing** is detected ahead **and** ≥ 70% of the ToF beam region is ground. Person rejected when either side is ≥ 50% walkable. With segmentation, adds "Path clear on the left/right" when a side is ≥ 60% walkable.
**Ground hazards** (Fast-SCNN, walking corridor = lower-centre band; 2 frames to enter, 3 to exit): Stairs ≥ 8%, Road ≥ 60%, Uneven ≥ 15%, Crosswalk ≥ 5% with left/right from its x-centre.
All thresholds are starting values in `FusionConfig`; tune on the test course. `Regions.beam*` must be measured on the mounted frame.

### 9.3 Integration steps
1. `flutter_blue_plus` in `pubspec.yaml` (pin the installed version). If `connect()` demands it, add `license: License.free`.
2. AndroidManifest: `BLUETOOTH_SCAN` (neverForLocation), `BLUETOOTH_CONNECT`, legacy `BLUETOOTH`/`BLUETOOTH_ADMIN`/`ACCESS_FINE_LOCATION` with `maxSdkVersion="30"`, `INTERNET`, `android:usesCleartextTraffic="true"`. Request Bluetooth permissions at runtime before `start()`.
3. Run `flutter analyze` and `flutter test test/fusion_engine_test.dart`; fix errors.
4. Implement `PerceptionModel.run(JpegFrame)` with the existing TFLite code: FOMO 20×20 grid centroids → divide by 20; Fast-SCNN mask downscaled (e.g. 256×128) → `SegSummary.fromMask`. Keep `frame.time` as `capturedAt`.
5. Settings screen: hotspot SSID/password (typed once — Android does not expose hotspot settings), threshold slider, tier selector for evaluation.
6. Save `remoteId` with `shared_preferences`.
7. Status UI: link state, mode, IP, ToF ok, threshold, firmware version, live video, alert log.

### 9.4 Models the app consumes
- **Fast-SCNN** — input 512×1024×3, 10-class output. Current export is float32 (4,485,332 B); **INT8 export pending**; **GPU delegate not supported** by the current export. Manuscript phone figure: 128 ms on 4 CPU threads.
- **FOMO v2** — MobileNetV2 α=0.35, input 160×160, output 20×20 grid (8 px cells) of Person/Vehicle/Obstacle centroids, INT8 70,736 B, threshold 0.70. Low recall (0.381 on Cityscapes), which is why "no detection" alone never cancels an alert.
- Latency budget end to end (capture → inference → decision → speech → reaction): **1.11 s** (v = 0.9 m/s, d = 2.0 m, d_safe = 1.0 m).

---

## 10. Class sets

**Segmentation (10):** Road · Sidewalk · Person (pedestrians, not riders) · Vehicle (cars, motorcycles, bicycles, tricycles, jeepneys, buses, trucks **and their riders**) · Boundary (walls, fences, gates) · Obstacle (poles, signs, garbage, boxes, carts, construction materials) · Vegetation · Stairs · Crosswalk · Uneven Pavement. Void = 255.
**Detection (3):** Person · Vehicle · Obstacle.
App groupings: walkable = {Sidewalk, Crosswalk, Uneven Pavement}; ground = {Road, Sidewalk, Crosswalk, Uneven Pavement}.

**⚠ Verify class IDs before wiring the model in.** The labeling export uses Background = 0, Road = 1 … Uneven Pavement = 10. The app's `SegClass` assumes Road = 0 … Uneven Pavement = 9. Read `configs/pathclear_classes.yaml` in the pipeline repo and the model's actual output layout, then make `SegClass` match.

---

## 11. Evaluation hooks to keep working

- Objective 2: **false-positive reduction vs a ToF-only baseline**, misses counted separately → `FusionStats` (`tofOnlyEntries`, `fusedProximityAlerts`, `suppressedAsGround`, `personNotBlocking`, `droppedBySuppression`, `staleTicks`).
- Ablation: `FusionConfig.tier` = `tofOnly` / `tofFomo` / `full`.
- Alert log with reason strings (`pc.alerts`) for trial records.
- Integration tests: link loss → standalone ≤ 3 s; mode change during walking; 10 repeated transitions settle ≤ 3 s; FOMO phone ↔ glasses agreement ≥ 95% (once standalone FOMO exists); wireless stability under load; thermal behaviour.

---

## 12. Unresolved — ask me before choosing

- Final phrase list (5–16) and recorded voice.
- Audio transducer: temple speaker vs DIY bone conduction at the temple tip (must not cover the ear canal).
- Battery: 14500 (on hand) vs 18650 vs 1500 mAh LiPo.
- One vs two ToF sensors.
- Whether to add BH1750 / IR illuminator to this prototype.
- Wi-Fi topology: glasses join phone hotspot (current) vs glasses SoftAP.
- Minimum Android spec (working figures: Android 10, 4 GB RAM, BT 5.0; recommended Android 14+, 8 GB, BT 5.2+ — not validated).
- Class ID numbering (§10).

---

## 13. Hygiene

- Keep secrets out of source and git: hotspot passwords, real `OTA_TOKEN`. `WIFI_SSID` / `WIFI_PASSWORD` in `config.h` stay empty in commits.
- Keep `.tflite` weights, captured frames, and build output out of git unless I say otherwise.
- Verify on hardware before calling anything done: flash, run the bench test step, report what was observed.
