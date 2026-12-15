# Perception

Two vision models with complementary jobs:

- **Fast-SCNN** (semantic segmentation) labels every pixel and answers *where can I walk?*
- **FOMO** (centroid object detection) lists objects and answers *what is in the way, and on which side?*

They are trained independently, so a detection from one can be cross-checked against the other.

## PathClear Class Set (segmentation)

| ID | Class | Includes | Learnable from Cityscapes |
| --- | --- | --- | --- |
| 1 | Road | Road surfaces and vehicle lanes | Yes |
| 2 | Sidewalk | Sidewalks and pedestrian walkways | Yes |
| 3 | Person | Pedestrians | Yes |
| 4 | Vehicle | Cars, motorcycles, bicycles, tricycles, jeepneys, buses, trucks | Yes |
| 5 | Boundary | Walls, fences, gates | Yes |
| 6 | Obstacle | Poles, signs, garbage, construction materials, boxes, carts | Yes |
| 7 | Vegetation | Grass, bushes, trees | Yes |
| 8 | Stairs | Stairways and steps | No: needs local data |
| 9 | Crosswalk | Visible pedestrian crossing markings | No: needs local data |
| 10 | Uneven Pavement | Damaged, irregular or uneven walking surfaces | No: needs local data |

The set consolidates Cityscapes' 19 classes by their consequence for a pedestrian and drops classes like sky. Simply renaming Cityscapes outputs cannot produce classes 8–10. The 19-class head is replaced with a 10-class head and fine-tuned on the Philippine dataset.

**Current model (epoch-16 adaptation).** It was trained on Cityscapes, so only classes 1–7 are active. The three inactive channels are gated to `-1e9` in the export. The app's model contract is in [the Android handoff notes](../history/android-baseline-handoff.md).

## FOMO Detection Class Set

| Class | Includes | Corresponding PathClear class |
| --- | --- | --- |
| Person | Pedestrians, riders of bicycles and motorcycles | Person |
| Vehicle | Cars, motorcycles, bicycles, jeepneys, buses, trucks | Vehicle |
| Obstacle | Poles, signs, garbage, construction materials, boxes, carts | Obstacle |

Regions such as road, sidewalk, crosswalk and uneven pavement are not objects, so they come from segmentation only.

### How FOMO works

- It uses the early MobileNetV2 layers and reduces the input to a grid at 1/8 resolution. Each cell is classified as one of the classes or as background.
  - The evaluated configuration is a 160×160 input with a 20×20 grid, so each cell covers 8×8 pixels.
- Neighbouring cells cluster into centroids, and the grid column maps to **left, centre or right**.
- **Known limits:**
  - Objects whose centres fall in the same cell count as one.
  - Adjacent objects can merge.
  - It gives no size or outline.
  - These are acceptable because an alert reports the presence and direction of obstacles, not their number.

## Pipeline

**Segmentation:**
1. Resize and normalise the frame.
2. Pass it through the Learning-to-Downsample, Global Feature Extractor, Feature Fusion and Classifier stages.
3. The result is a 10-class pixel mask.

**Detection:**
1. Resize the frame.
2. Run the MobileNetV2 stem and the grid classifier.
3. Cluster cells into centroids and map each to left, centre or right.
4. The result is a list of `{class, direction}`.

## Training data

- **Pretraining:** Cityscapes, which is vehicle-viewpoint and foreign.
- **Fine-tuning:** a custom Philippine head-level dataset of 500 images captured with the same NoIR ESP32-CAM (at least 300 daylight and 200 IR low-light). It covers four outdoor NCR sites and one indoor public site and is annotated in CVAT with pixel masks for Fast-SCNN and object labels for FOMO.
- Sites were chosen purposively so that every class has instances (stairs, crosswalks, damaged pavement).
- The IR-inclusive imagery has a colour cast. No correction is applied, because segmentation relies on structure, not colour.
- Beyond the illuminator throw, night frames go black, which has no analogue in Cityscapes.
