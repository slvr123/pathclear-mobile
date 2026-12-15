# Sensor fusion and alerts

## Why fuse

- **ToF** measures distance but cannot say *what* it hit.
- **Vision** says what is there and where it sits in the frame, but gives no metric distance.

Fusing them should cut false positives relative to a ToF-only baseline. That reduction is the headline fusion metric.

## Fusion

**Inputs**
- The state of the Wi-Fi and BLE links
- The ToF reading(s)
- FOMO detections
- The Fast-SCNN mask, in phone-connected mode
- Timestamps for every stream
- The camera-to-sensor alignment
- The alert distance threshold

**Steps**
1. The **mode selector** picks phone-connected or standalone mode from the link state and announces any change.
2. The streams are synchronised by timestamp, and the ToF values are filtered.
3. Each distance is mapped to the **centre region** of the frame, since ToF looks straight ahead.
4. Object class and distance are combined into a **risk level**.
5. Direction is derived:
   - **Phone-connected mode:** from the walkable surface in the segmentation mask.
   - **Standalone mode:** from the FOMO grid column (left, centre or right).

**Outputs**
- The active mode
- A fused `{class, distance, direction}`
- The safe walking direction (phone-connected mode only)
- The phrase ID to play
- Metrics: fusion accuracy, false-positive reduction, latency and mode-switch time

## Issuance rules

These rules are shared by both modes. Audio is the only channel, so the composition and timing of alerts are treated as design variables.

1. **Issue on transition** into a hazard state, not continuously.
2. **Don't repeat** while the condition persists.
3. **Suppress** for a fixed interval after each utterance.
4. **Evaluate only within the walkable corridor** directly ahead. Hazards outside the corridor and non-blocking people are ignored.
5. **Use the user's alert distance threshold**, set with the O&M instructor during training and kept across sessions.
6. **Give no feedback** for void or unclassified regions.
7. **Never instruct the user to cross.** At a crosswalk, report only its presence and the user's alignment.
8. **Report stairs** only when they are entered within the corridor, and give no step-height guidance.

## Alert content

| Mode | May say |
| --- | --- |
| Phone-connected | Obstacle category, distance and direction; direction of the traversable surface; crosswalk presence and alignment; stairs |
| Standalone | Obstacle category (person, vehicle or obstacle), ToF distance, and direction (left, centre or right) |
| Both | Mode-change announcements; "cannot provide alerts" on inference failure |

## Tuned by iteration, not by spec

The **suppression interval** and the **illuminator throw** cannot be derived from datasheets. They are set by measuring the assembled system. An interval that is too short floods the user with speech; one that is too long misses hazards.

## Latency budget

A warning must arrive while the user is still a safe stopping distance from the hazard:

```
t_end_to_end ≤ (d_sensed − d_safe) / v,   with v = 0.9 m/s (the faster of the cited cane-user speeds)
```

For example, a hazard sensed at 2.0 m that needs a warning 1.0 m before the user reaches it allows 1.11 s from capture to the end of speech. The design target is **≤ 400 ms end-to-end**. Every 100 ms of delay is 9 cm walked.
