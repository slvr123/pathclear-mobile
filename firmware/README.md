# PathClear glasses firmware — wiring, flashing and bring-up

This folder is the Arduino firmware for the glasses. It lives in the same repository as the Flutter app only so the project stays in one place; the app does not build or import anything from here. Open and flash it from the Arduino IDE (section 4), not from Flutter or VS Code's Flutter tooling.

Do not commit `config.h` with your real hotspot name and password: put the placeholders back before committing.

Board assumed: **Seeed Studio XIAO ESP32S3 Sense** (the XIAO with the camera expansion board on top).
Firmware status: all files pass a syntax check against ESP32 Arduino core 3.3.9. It has **not** been run on hardware.

## 1. Before you start

You also need these, which are not in your parts list:

- **Soldering iron and solder.** The XIAO, the MAX98357A board and the VL53L1X board usually ship with loose header pins, and the speaker wires must be soldered to the amplifier output. Female-to-female jumper wires only work after the headers are soldered on.
- **A holder for the 14500 cell** (AA-size holder with wire leads) — only for the battery stage.
- **The Wi-Fi/Bluetooth antenna** that comes with the XIAO, clipped onto the board. Range is poor without it.

## 2. Wiring

XIAO header labels are printed on the board (D0–D10, 3V3, GND, 5V).

| From | Pin | To XIAO | Note |
|---|---|---|---|
| VL53L1X | VIN | 3V3 | |
| VL53L1X | GND | GND | |
| VL53L1X | SDA | D4 (GPIO5) | |
| VL53L1X | SCL | D5 (GPIO6) | |
| VL53L1X | XSHUT, GPIO1 | not connected | |
| MAX98357A | LRC | D0 (GPIO1) | |
| MAX98357A | BCLK | D1 (GPIO2) | |
| MAX98357A | DIN | D3 (GPIO4) | |
| MAX98357A | GND | GND | |
| MAX98357A | VIN | **5V** on power bank / **3V3** on battery | see section 3 |
| MAX98357A | GAIN, SD | not connected | default gain 9 dB |
| Speaker | 2 wires | MAX98357A + and − outputs | polarity does not matter for one speaker |
| 1000 µF capacitor | + leg (longer) | MAX98357A VIN | place it at the amplifier |
| 1000 µF capacitor | − leg (stripe side) | MAX98357A GND | **reversed polarity destroys it** |

Camera: plug the camera ribbon into the Sense board. It uses internal pins, so no wires.

Do not use D2 (a boot strapping pin) or D8/D9/D10 (shared with the SD card slot on the Sense board).

The XIAO has only one GND pin and one 3V3 pin, and two boards need each. Join the wires by soldering them together (the capacitor legs make a convenient joining point for the amplifier VIN and GND).

## 3. Power

**Stage 1 — power bank (do this first).** USB-C cable from the power bank to the XIAO. Amplifier VIN goes to the XIAO **5V** pin. Some power banks switch off when the load is small; if the glasses die after about 30 seconds, use a different power bank or one with a low-current mode.

**Stage 2 — 14500 cell.**

- Solder the holder leads to the two **BAT pads on the underside** of the XIAO. Negative is the pad nearer the USB port, positive is the pad farther from it. Check with a multimeter before connecting.
- Move amplifier VIN from **5V to 3V3**: the 5V pin has no voltage on battery power. Audio is quieter at 3.3 V (about 0.6 W maximum into 8 Ω instead of about 1.4 W).
- The XIAO charges the cell through USB-C at only 50 mA, so a full charge takes many hours. Charging the cell in an external Li-ion charger is faster.
- Use a **protected** 14500 cell (one with a built-in protection circuit). I could not confirm that the XIAO cuts off a cell that is discharged too far.
- Never short the cell and never connect it backwards.

## 4. Arduino IDE setup

1. Boards Manager: install **esp32 by Espressif Systems**, version **3.3.x**. The firmware was checked against 3.3.9. Version 4.0.0 exists but was not checked; if it gives compile errors, install 3.3.9.
2. Library Manager: install **VL53L1X by Pololu**.
3. Open `firmware/firmware.ino`.
4. Tools menu:
   - Board: **XIAO_ESP32S3**
   - PSRAM: **OPI PSRAM** (the camera needs it)
   - USB CDC On Boot: **Enabled**
   - Partition Scheme: **Default with spiffs (3MB APP/1.5MB SPIFFS)**
5. Wi-Fi: by default (`WIFI_USE_SOFTAP 1`) the glasses host their own network `PathClear-Glasses` (password in `SOFTAP_PASSWORD`, glasses at `192.168.4.1`). Join it from the phone's Wi-Fi settings and choose to stay connected when the phone warns it has no internet. To have the glasses join the phone's hotspot instead, set `WIFI_USE_SOFTAP 0` and set `WIFI_SSID` / `WIFI_PASSWORD` or send them from the app over Bluetooth (section 6).
6. Upload. If the port does not appear, hold the **B (boot)** button while plugging in USB.
7. Open Serial Monitor at 115200 and press the reset button. Each part logs its startup result under `[cam]`, `[amp]`, `[tof]`, `[wifi]`, `[ble]` and `[web]`, and a `[status]` line (with the IP address) follows every 5 s. Type `s` and press Enter for it at any time.

## 5. Bring-up tests, in order

Do them one at a time. Add the next part only after the current one passes.

| # | Test | How | Pass |
|---|---|---|---|
| 1 | Board alone | Upload, type `s` | Status line prints |
| 2 | Audio | Wire the amplifier and speaker. Type `p3` | You hear "Obstacle ahead" (beeps mean the clip is missing or unreadable) |
| 3 | Distance sensor | Wire the VL53L1X. Reset. Hold a hand 50 cm in front | Serial prints `[alert] obstacle at ... mm` and the speaker sounds once |
| 4 | Wi-Fi + camera | Phone hotspot on. On the phone browser open `http://<ip>:81/stream` | Live video |
| 5 | Voice clips | Open `http://<ip>/clips` | 13 clips listed (installed from the firmware on first boot) |
| 6 | BLE | Install **nRF Connect** on the phone. Connect to **PathClear**. Enable notifications on characteristic `...0002` | Distance values update about 10 times per second |
| 7 | Phone mode | With BLE connected and the hotspot on | Speaker says "Phone connected mode" |
| 8 | Phrase ID | In nRF Connect write byte `05` to characteristic `...0003` | You hear "Person ahead" |
| 9 | Link loss | Disconnect BLE or turn the hotspot off | "Standalone mode" is spoken; time it against the 3 s requirement |
| 10 | Threshold | Write `E8 03` (1000 mm) to `...0004`, power-cycle, type `s` | `thr=1000` after restart |

## 6. BLE interface (for the Flutter app)

Service `7a1c0001-5f3e-4c8b-9d2a-70617468636c`

| Characteristic | UUID ends | Direction | Data |
|---|---|---|---|
| Distance | `...0002` | notify, read | uint16 little-endian, millimetres; `0xFFFF` = no valid reading |
| Phrase ID | `...0003` | write | 1 byte; `0` = heartbeat, no sound |
| Alert threshold | `...0004` | read, write | uint16 little-endian, millimetres (300–3500); saved in flash |
| Status | `...0005` | read, notify | text, e.g. `mode=phone;ip=192.168.43.57;wifi=up;ssid=MyPhone;cam=ok;tof=ok;thr=1500;fw=0.2.0` |
| Hotspot | `...0006` | write | UTF-8 `ssid` + newline + `password` (SSID 1–32 bytes, no `;`; password ≤ 64). Saved in flash; the glasses rejoin at once |

The app reads the glasses' IP from the Status characteristic, then opens `http://<ip>:81/stream`.

Hotspot mode only (`WIFI_USE_SOFTAP 0`): after the first flash, open the PathClear app's Device tab, wait for "Connected", type the phone hotspot name and password under **Glasses Wi-Fi** and send. The glasses save them and use them after every restart, so `WIFI_SSID` / `WIFI_PASSWORD` in `config.h` are only a fallback.

The app writes phrase ID `0` every 500 ms as a heartbeat, and `PHONE_HEARTBEAT_REQUIRED` is `1`, so the glasses fall back to standalone about 3 s after the app stops. For bench tests with nRF Connect (no heartbeat) set it to `0`.

## 7. Phrase IDs and clips

Clips live in flash as `/clips/NNN.wav`: WAV, 16-bit PCM, mono, 16000 Hz. The 13 clips in `clips/` are built into the firmware (`clips.h`) and copied to flash on boot when missing, so a fresh flash speaks right away. A clip uploaded over Wi-Fi replaces the built-in one until flash is erased. A missing or unreadable clip plays beeps instead. After changing a file in `clips/`, run `python make_clips_h.py` (for newly flashed glasses) and upload it with `upload_clips.bat <ip>` (glasses that already have the old clip keep it across reflashes).

The 13 clips in `clips/` are **computer-voice placeholders** so the prototype can speak today. IDs 1–4 are used by the firmware. IDs 5–13 are a proposed starting list only; the team decides the real phrase list and records the final clips.

| ID | Phrase | ID | Phrase |
|---|---|---|---|
| 1 | Standalone mode | 8 | Crosswalk ahead |
| 2 | Phone connected mode | 9 | Uneven pavement ahead |
| 3 | Obstacle ahead | 10 | Obstacle on the left |
| 4 | PathClear cannot provide alerts | 11 | Obstacle on the right |
| 5 | Person ahead | 12 | Path clear on the left |
| 6 | Vehicle ahead | 13 | Path clear on the right |
| 7 | Stairs ahead | | |

Convert your own recording: `ffmpeg -i input.m4a -ar 16000 -ac 1 -c:a pcm_s16le 014.wav`
Upload one clip: `curl --data-binary @014.wav "http://<ip>/clip?id=14"`
List clips: open `http://<ip>/clips`

## 8. What this build does not do yet

- **No on-board FOMO.** Standalone mode is distance-only ("Obstacle ahead"), which is capability tier 1. Tier 2 comes later.
- **No BH1750, no IR illuminator**, no day/IR switching — those parts are not in the current kit.
- **One VL53L1X.** A second sensor needs its XSHUT pin wired so the two can be given different addresses.
- The web server has no password. Anyone on the same hotspot can view the stream. Acceptable for bench tests, not for the usability study.

## 9. Differences from the 30 Oct source-of-truth document

- The board is now a XIAO ESP32S3, not the AI-Thinker ESP32-CAM. The pin map above replaces the ESP32-CAM pin notes (I²C on GPIO4/13, the GPIO25/26 argument for I²S). Chapter 3, the BOM and the figures still describe the ESP32-CAM.
- The CPU runs at 80 MHz in both modes in this build, because there is no on-board model to run at 240 MHz yet.
- The camera streams 800×600 (the closest standard size to 800×400). Change `CAM_FRAME_SIZE` in `config.h` if needed.
