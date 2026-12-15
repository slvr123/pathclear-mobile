# Hardware

| Component | Purpose |
| --- | --- |
| NoIR ESP32-CAM (OV2640) | Forward camera; runs FOMO in standalone mode |
| 850 nm IR illuminator | Lights the scene below the ambient-light threshold |
| BH1750 ambient-light sensor | Drives automatic daylight/IR capture switching |
| VL53L1X ToF sensor(s) | Distance to objects in the forward sector (27° cone) |
| PCF8574 I²C I/O expander | Hosts the ToF sensors on the bus (XSHUT control) |
| MAX98357A I²S amplifier + speaker | Temple-mounted speaker for spoken alerts |
| 1500 mAh LiPo + TP4056 charger | Power |
| 3.3 V buck-boost converter | Stable rail across the 2.5–4.2 V cell range |
| 470–1000 µF / 6.3 V capacitor | Covers ESP32-CAM current bursts until the regulator catches up |
| Glasses frame / mount | Keeps the camera and ToF near the line of sight |
| Android phone (Android 14+) | Runs the app and phone-side models; the single latency test device |
| ESP32-CAM-MB programmer | Flashing and bench testing |

## NoIR caveat

The IR-cut filter has been removed permanently, so daylight frames include infrared and have a colour cast. Training and deployment use the same camera so their imaging matches. Results do not transfer to unmodified RGB cameras.

## Power

- **Runtime estimate:** `0.8 × capacity_mAh ÷ average_mA`. For example, 800 mAh at 200 mA lasts about 4 h.
- **Wi-Fi is the largest consumer.** The ESP32 datasheet gives 180–240 mA while transmitting, 95–100 mA while receiving, and 20–31 mA in modem sleep at 80 MHz. The levers are lower transmit power, a longer power-save listen interval and a lower frame rate (3 fps keeps the radio active for far less of each second than 20 fps).
- **CPU clock:** 80 MHz in phone-connected mode, because the camera JPEG-encodes in hardware and the CPU mostly forwards data. 240 MHz in standalone mode, for FOMO. Standalone mode stops Wi-Fi streaming, so its net current change has to be measured rather than assumed.
- **ToF duty cycle:** 10 Hz with a 33 ms timing budget is about a 33% duty cycle at ≤ 20 mW. Hardware standby (XSHUT low) draws about 5 µA.
- **Regulator:** the ESP32-CAM's on-board AMS1117 is linear, at roughly 63–66% efficiency for 5 V → 3.3 V. A buck-boost converter reaches about 90%.

## Power test (summary)

- **Setup:** a multimeter in series at the battery output, with the phone hotspot about 1 m away.
- **Procedure:** 15-minute recordings with 30 readings each, 3 repetitions of each configuration and state.
- **Operating states:**
  - S1 connected idle
  - S2 streaming baseline
  - S3 standalone
  - S4 phone-connected
- **Acceptance:**
  - The optimised configuration (C4) in S3 draws at least 50% less current than the baseline (C0).
  - Runtime is at least 4 h.
  - The ToF alert for obstacles closer than 1 m has the same latency at every frame rate.
