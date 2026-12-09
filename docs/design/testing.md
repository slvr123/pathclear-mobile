# Testing and evaluation

## Environments

1. **Bench:** each component checked against a reference: ranging at marked distances, illuminance against a light meter, audio at a fixed distance.
2. **Outdoor course:** stations reproducing Philippine sidewalks: a section narrowed by a pole, a stationary vehicle, a wall used as a shoreline, damaged pavement, a crosswalk.
3. **Indoor course:** a corridor, a doorway and a stairway (a shorter course).

**Rules for every case**
- Run in daylight and in IR low light, outdoors in dry weather only, on one Android 14+ phone. Timings are specific to that phone.
- Cases that apply to both modes are run in both.
- Cases that need segmentation are run in phone-connected mode only.

## Test cases

| ID | What it checks | Pass condition (short) |
| --- | --- | --- |
| ML-01 | TFLite model loads and infers | Every pixel gets exactly one class-set label or void |
| ML-02 | Segmentation accuracy | Per-class mIoU and pixel accuracy, walkable classes reported separately |
| ML-03 | Robustness to illumination | ML-02 repeated for daylight and IR; difference recorded |
| ML-04 | False-safe error | Road-as-Sidewalk Error Rate reported alongside mIoU |
| ML-05 | Segmentation deployment cost | Quantisation loss within threshold; mean and worst latency; peak RAM OK |
| ML-06 | FOMO cost on the ESP32-CAM | As ML-05, on the board |
| ML-07 | FOMO accuracy | Precision, recall and F1 per class and per illumination |
| ML-08 | FOMO consistency across devices | Phone and ESP32 agree on class and grid cell for ≥ 95% of detections |
| HW-01 | Image capture and IR | No dropped or corrupt frames; scene resolvable out to the illuminator throw |
| HW-02 | BH1750 and capture switching | Within tolerance; switches within one cycle without oscillating |
| HW-03 | ToF ranging | Within tolerance; reduction in sunlight measured |
| HW-04 | Audio | Every stored phrase intelligible, unclipped and complete |
| HW-05 | Power and endurance | Current, voltage and runtime recorded per mode |
| INT-01 | Both links under load | Frame rate sustained; readings within budget; correct clip plays |
| INT-02 | Link loss → standalone | Standalone within 3 s, announced; obstacle still reported; no stale alerts |
| INT-03 | Phone-connected behaviour | Alert before contact; walkable direction; crosswalk and alignment; stairs |
| INT-04 | Alert discipline and scope | One alert on entry; none during suppression or outside the corridor; no crossing instruction |
| INT-05 | Performance and thermals | End-to-end time, direction accuracy, false-positive reduction against ToF-only; no throttling |
| INT-06 | Standalone behaviour | Category, distance and direction only; nothing about ground, crosswalks or stairs |
| INT-07 | Mode change while walking | Switches and returns within 3 s, announced; same alert for the same object; clean 80↔240 MHz change |
| INT-08 | Repeated mode changes | 10 interruptions settle within 3 s; no oscillation; one announcement each |

## Model validation

- **Site-disjoint partitions:** no site contributes to more than one partition. Validation uses **leave-one-site-out** cross-validation over 5 folds (4 outdoor sites and 1 indoor), which guards against site leakage.
- **Staged segmentation checkpoints:** the Cityscapes-pretrained model, the model after the first fine-tune, and the model after staged adaptation, all evaluated on held-out target data.
- **Quantised against float:** final numbers come from the quantised TFLite model on the deployment device, with the float model evaluated to measure quantisation loss.
- **Three-arm ablation:** ToF → ToF+FOMO → ToF+FOMO+Fast-SCNN, run on the same course with the same hazards and rules. Arms 1 and 2 are compared, then arms 2 and 3. False positives and missed hazards are reported separately.

## Usability evaluation

- **Course:** a standardised obstacle course with 15 visually impaired participants (see [CONTEXT.md](../../CONTEXT.md#people)). Participants keep their white cane.
- **Measures:** task completion time, collision count, accuracy in identifying direction, and the System Usability Scale.
- **ISO/IEC 25010 survey:** five-point Likert questionnaires for IT and for non-IT/target respondents, covering Functional Suitability, Performance Efficiency, Interaction Capability, Reliability and Safety.

## Operating procedure (as tested)

1. **Prepare:** charge the glasses and the phone, and clean the camera and ToF windows. Occlusion degrades output without raising a fault.
2. **Start up:** the glasses boot in standalone mode. Launching the app and bringing up both links switches to phone-connected mode, which is announced.
3. **Configure:** set the alert threshold with the O&M instructor. It is kept across sessions.
4. **Wear:** the speaker reaches the ear without blocking the ear canal, because ambient traffic sound stays primary.
5. **Operate:** the user walks with the cane and normal technique. Event-driven alerts; presence and alignment only at crossings.
6. **Fault:** on link loss, the system announces it and switches to standalone mode. If standalone inference fails, the user is told alerts are unavailable.
7. **Shut down:** close the app, power off and recharge.
