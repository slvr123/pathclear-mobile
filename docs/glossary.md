# PathClear glossary

Domain terms for PathClear, a smart-glasses obstacle-awareness aid for visually impaired pedestrians, with a paired Android app. These definitions come from the thesis manuscript (Chapters 1–3, November 2026). Where the app uses a different label, it is listed as an alias.

## System

**PathClear glasses**: the wearable. It carries the camera, the Time-of-Flight sensor(s), the ambient-light sensor, the speaker and the battery.

**Companion app**: the Flutter Android app paired with the glasses. In phone-connected mode it runs perception and fusion. It also holds the alert distance threshold and shows the mode and the state of each link.

**Electronic Travel Aid (ETA)**: a device that senses the environment and reports it through a non-visual channel. PathClear is an ETA: it senses, interprets and reports. It does not plan routes or work out the user's position.

## Operating modes

**Phone-connected mode**: the preferred mode. The glasses stream frames over Wi-Fi and exchange ranging values and alert commands with the phone over BLE. The phone runs Fast-SCNN, FOMO and fusion. It requires *both* links. _App label: Full Perception._

**Standalone mode**: the fallback when either link is lost. The glasses run FOMO on board, combine it with ToF ranging and play stored alerts themselves. It reports object category, distance and coarse direction only. _App label: Standalone Perception._

**Mode preference**: the user's choice in the app (Automatic, Full Perception or Standalone Perception). Automatic is a preference, not a third mode: it resolves to phone-connected mode when the links are up and to standalone mode otherwise.

**Mode manager**: the glasses-firmware component that watches both links, selects the operating mode and announces each change.

**Capability tier**: one of three levels of perception, each adding to the one below:
1. ToF ranging alone: distance, with no identity.
2. ToF + FOMO: adds person, vehicle and obstacle identity and direction (standalone mode).
3. ToF + FOMO + Fast-SCNN: adds the walkable surface, stairs, crosswalk and uneven pavement (phone-connected mode).

Losing the phone drops the system from tier 3 to tier 2, never to silence.

## Perception

**PathClear Class Set**: the 10 segmentation classes: Road, Sidewalk, Person, Vehicle, Boundary, Obstacle, Vegetation, Stairs, Crosswalk and Uneven Pavement. It consolidates the 19 Cityscapes classes by their consequence for a pedestrian. Stairs, Crosswalk and Uneven Pavement have no Cityscapes counterpart.

**FOMO Detection Class Set**: Person, Vehicle and Obstacle. Each is defined identically to the class of the same name in the PathClear Class Set.

**Void**: pixels or objects outside the class sets. They produce no classification-based feedback.

**Walkable class**: a class in the PathClear Class Set designated as safe to walk on.

**Traversable region**: the union of pixels in walkable classes. It is a property of the surface, independent of approaching obstacles. It exists only in phone-connected mode.

**Walkable corridor**: the region directly ahead of the user. Alerts are evaluated only inside it.

**Forward sector**: the area covered by the camera and the ToF cone. Anything behind the user, outside the field of view or above it is out of scope.

**Shoreline**: a continuous boundary that a cane user follows (a curb, wall, gutter or grass edge). It is not a separate class: walls belong to Boundary, grass edges to Vegetation, and curbs and gutters to the adjoining Sidewalk or Road. PathClear gives no shorelining guidance.

**Road-as-Sidewalk Error Rate**: the share of true road pixels predicted as sidewalk. This is the false-safe failure, because it presents vehicle space as walkable. It is always reported alongside mIoU and never replaced by it.

## Sensing

**Time-of-Flight (ToF) sensor**: a single-point VL53L1X range sensor. It returns one distance per measurement cycle across a 27° cone. It is the metric anchor for fusion. Its range is reduced in direct sunlight.

**NoIR camera**: the ESP32-CAM (OV2640) with its infrared-cut filter permanently removed. Daylight frames therefore have a colour cast, and the training data uses the same camera.

**Capture mode**: daylight or infrared. It is chosen automatically from the BH1750 ambient-light reading, and infrared capture turns on the 850 nm illuminator.

**Illuminator throw**: the distance at which the scene is still resolvable at night. It is measured on the assembled glasses, not taken from a datasheet.

## Fusion and feedback

**Sensor fusion**: combines the ToF distance with FOMO detections and the Fast-SCNN mask into one estimate of obstacle class, distance and direction (plus the walkable direction in phone-connected mode).

**Hazard state**: the condition in which a fused obstacle lies inside the walkable corridor and within the alert distance threshold.

**Alert**: a short spoken phrase stating obstacle category, distance and direction, or the direction of the traversable surface. It is issued on *entering* a hazard state, never repeated while the state persists, and suppressed during the suppression interval.

**Suppression interval**: a fixed silent period after each utterance. Its value is set by iteration, not by specification.

**Alert distance threshold**: a user-adjustable distance at which hazards become alerts. It is tuned with the orientation and mobility instructor and copied to the glasses so it also applies in standalone mode.

**Phrase identifier**: the ID of a pre-recorded clip in the glasses' flash memory. In phone-connected mode the phone sends IDs, not audio, so both modes speak identical wording.

**Mode announcement**: the spoken notice played on every change of operating mode.

**Crosswalk presence and alignment**: what PathClear reports at a marked crossing (phone-connected mode only). It never instructs the user to cross, judges signal state or predicts vehicle movement.

## People

**Orientation and Mobility (O&M)**: training in safe, independent travel. Prior O&M training and habitual white-cane use are required of test participants.

**Participant**: a visually impaired adult aged 21–40, with severe impairment or blindness (worse than 6/60), prior O&M training, white-cane use and no hearing impairment. Participants keep their cane throughout testing.
