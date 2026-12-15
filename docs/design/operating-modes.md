# Operating modes

PathClear is designed to **degrade rather than fail**. A user travelling alone who loses all feedback mid-route is worse off than one who gets reduced feedback. Decision record: [ADR 0001](../adr/0001-dual-mode-with-standalone-fallback.md).

## Capability tiers

| Tier | Components | Available in | Adds |
| --- | --- | --- | --- |
| 1 | ToF only | Fallback within standalone mode | Distance, with no identity |
| 2 | ToF + FOMO | Standalone mode | Person, vehicle or obstacle identity, and left/centre/right direction |
| 3 | ToF + FOMO + Fast-SCNN | Phone-connected mode | Walkable surface, its direction, stairs, crosswalk presence and alignment, uneven pavement |

The tiers double as the **three-arm ablation** used in evaluation (see [testing](testing.md)).

## Mode comparison

| | Phone-connected | Standalone |
| --- | --- | --- |
| Requires | Wi-Fi **and** BLE links | Nothing |
| FOMO runs on | Phone | ESP32-CAM (int8) |
| Fast-SCNN | Phone | — |
| ESP32 clock | 80 MHz (mainly forwards JPEG frames) | 240 MHz (sustained inference) |
| Wi-Fi streaming | Yes | No |
| Reports | Category, distance, direction, walkable direction, crosswalk presence and alignment, stairs | Category, distance, coarse direction |
| Alert origin | Phone sends a phrase ID | Glasses decide locally |

## Switching rules

- The glasses **start in standalone mode**, so alerts are available immediately.
- Phone-connected mode requires **both** links. Losing either switches to standalone mode.
- Every change is **announced by speech**.
- **Target timings (from tests INT-02, INT-07 and INT-08):**
  - The switch happens within 3 s of losing a link.
  - The system returns within 3 s of both links being restored.
  - There is no oscillation during repeated short interruptions.
  - Each change is announced exactly once.
- The same obstacle gets the **same category alert before and after a switch**, because the same FOMO model runs in both modes.
- **No alert is issued from stale data received before a link loss.**
- If standalone inference fails, alerts stop and the user is told the system cannot provide alerts.
- In standalone mode, the ToF proximity warning does **not** wait for FOMO, so close-range alerts are not held back by detector latency.

## App mode preference

The companion app offers a mode preference: **Automatic** (the default; phone first, glasses as fallback), **Full Perception** or **Standalone Perception**. This is a user preference layered on the automatic switching above. Automatic is not a third mode.
