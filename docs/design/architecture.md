# Architecture

PathClear is a three-tier architecture (presentation, application and data) deployed on **two devices**: the glasses and an Android phone. The tiers are logical. The application and data tiers span both devices, and which device does the work depends on the [operating mode](operating-modes.md).

The split follows from power and memory limits. Fast-SCNN does not fit on an ESP32-class microcontroller, which has 520 KB of SRAM, 4 MB of PSRAM and runs at up to 240 MHz. A phone runs Fast-SCNN at interactive rates. FOMO was designed for microcontrollers, so the glasses can still interpret the scene without the phone.

```
            Glasses (ESP32-CAM)                          Android phone (companion app)
 ┌──────────────────────────────────────┐        ┌──────────────────────────────────────┐
 │ Data:  OV2640 NoIR cam, 850nm IR LED, │ Wi-Fi  │ Fast-SCNN (TFLite, 10 classes)       │
 │        BH1750, VL53L1X via PCF8574    │ frames │ FOMO (TFLite)                        │
 │        flash: FOMO int8, clip library,├───────►│ Sensor fusion                        │
 │        alert threshold copy           │  BLE   │ Feedback module (issuance rules)     │
 │ Logic: capture + day/IR switching,    │◄──────►│ Settings: alert threshold, mode/link │
 │        mode manager, standalone FOMO  │ ToF ↑  │          status display              │
 │        + reduced fusion, speaker drive│ IDs ↓  │ Stored: models, class mapping,       │
 │ Presentation: MAX98357A + speaker     │thresh↓ │         threshold                    │
 └──────────────────────────────────────┘        └──────────────────────────────────────┘
```

## Presentation tier

- **Audio:** a temple-mounted speaker, driven by a MAX98357A I²S amplifier, plays **pre-recorded clips from the glasses' flash memory**. Each clip states a category, distance or direction, or announces a mode change.
  - In phone-connected mode, a clip plays only when the phone sends its **phrase identifier**.
  - In standalone mode, the glasses originate alerts themselves.
  - Both modes use the same clip library, so the wording is identical whichever device issued an alert.
- **App:** the app exposes the **alert distance threshold** and shows the current mode and the state of each link. The threshold is copied to the glasses whenever they are connected.
- This tier decides only *how* an alert is delivered. *Whether* an alert is issued is decided by the feedback logic.

## Application tier

**Glasses firmware**
- Controls capture and switches between daylight and IR based on the BH1750 reading.
- Manages the sensor bus through the PCF8574 I²C expander.
- Handles the links and drives the speaker.
- **Mode manager:** with both links up, the glasses are in phone-connected mode, stream frames and run at 80 MHz. When either link drops, it switches to standalone mode: it raises the clock to 240 MHz, starts on-board FOMO and plays an announcement. It reverses these changes when both links return.
- **Standalone fusion:** takes direction from the FOMO grid column and distance from ToF, then applies the *same* issuance rules as the phone.

**Companion app** (phone-connected mode)
- **Fast-SCNN:** labels every pixel with the PathClear Class Set, giving the extent and continuity of walkable ground.
- **FOMO:** reports persons, vehicles and obstacles as discrete detections.
- **Sensor fusion:** ToF readings are metric anchors for the forward sector, while direction and ground class come from the vision outputs. See [fusion and alerts](fusion-and-alerts.md).
- **Feedback module:** decides whether the fused estimate warrants an alert.

## Data tier

- **Runtime sources:** the camera stream, the IR illuminator, the BH1750 illuminance reading and the VL53L1X range(s), aligned with the camera's forward direction.
- **Stored on the glasses:** the int8 FOMO model, the clip library and a copy of the threshold.
- **Stored on the phone:** the Fast-SCNN model, the phone FOMO model, the class-set label mapping and the threshold.
- **Privacy:** frames are processed in volatile memory and discarded. They are never persisted or sent beyond the paired phone, and in standalone mode they never leave the glasses. The training dataset is collected in separate sessions and is not part of runtime storage.

## Inter-device links

| Link | Direction | Carries |
| --- | --- | --- |
| Direct Wi-Fi | glasses → phone | Image stream (high bandwidth) |
| BLE | glasses → phone | ToF readings |
| BLE | phone → glasses | Phrase identifiers, alert threshold |

Alerts travel as IDs rather than synthesized audio, so they do not compete with the image stream for bandwidth. **Losing either link is treated as a degraded mode, not a fault.** See [operating modes](operating-modes.md) and [ADR 0003](../adr/0003-phrase-ids-over-ble.md).
