# Model selection

All accuracy figures are **preliminary, measured on the Cityscapes validation split (500 images)**. They show that the pipeline works and do not represent Philippine performance. Deployment costs (parameters, operations and file size) are fixed by architecture, so they are final. Decision record: [ADR 0002](../adr/0002-fast-scnn-plus-fomo-in-both-modes.md).

## Constraints

- **Deployment gates come first.** A model that exceeds the memory or latency budget is rejected regardless of its accuracy.
- **Detection (FOMO):**
  - Measures are precision, recall and F1, scored by same-class one-to-one centroid matching within one grid cell (8 px).
  - **Recall is weighted highest**, because a missed obstacle is the most dangerous failure.
- **Segmentation:**
  - Measures are pixel accuracy, mIoU, macro Dice and road↔sidewalk confusion.
  - Pixel accuracy is reported but not treated as primary.
  - **Road-as-sidewalk** is the safety-critical direction.
- **Latency:** see the budget in [fusion and alerts](fusion-and-alerts.md#latency-budget). The target is ≤ 400 ms end-to-end.

## Selected configuration

| Mode | Model | Why | Still to prove in Thesis 2 |
| --- | --- | --- | --- |
| Phone | Fast-SCNN, epoch-16 PathClear adaptation | +5.21 mIoU over the remapped original; 1.65% road-as-sidewalk; best average rank among published real-time segmenters | Accuracy on the Philippine NoIR data; Stairs, Crosswalk and Uneven Pavement; phone latency alongside FOMO |
| Phone + standalone | FOMO v2 (object weight 10, threshold 0.70) | Cheapest of 5 detectors and on the accuracy-cost Pareto front; best F1 per unit of compute; same detector in both modes | Accuracy on PathClear footage; meeting the latency budget on the ESP32-CAM (currently 2.21 s per frame) |

## Fast-SCNN results (7 active classes, Cityscapes val)

| Model | Pixel acc. | mIoU | Macro Dice | Road→sidewalk | Sidewalk→road |
| --- | --- | --- | --- | --- | --- |
| 19-class, epoch 19, remapped | 89.96% | 63.39% | 74.86% | 1.69% | 16.71% |
| **PathClear adaptation, epoch 16** | **92.63%** | **68.60%** | **79.63%** | **1.65%** | 17.36% |

The adaptation froze the feature layers and trained only the new 10-class classifier for 16 epochs. The model has about 1.16 M parameters.

## Detector trade-off

FOMO v2 has the lowest compute (16.3 M MACs) and the smallest INT8 file (70,736 B) of the five candidates (SSDLite-MobileNetV2, YOLO-FastestV2, ESPDet-Pico, YOLO11n and FOMO). It also has the **lowest F1** (0.498, against 0.621 for SSDLite). The lower F1 is accepted on the phone so that detection behaves identically in both modes.

## Measured deployment status

| Target | Measurement |
| --- | --- |
| ESP32-CAM, FOMO v2 | 2.21 s per frame; 396 KB arena (needs PSRAM); no memory growth over 10 min |
| ESP32-CAM, FOMO v2 + MicroSeg | 2.96 s per frame (0.34 fps), far above the 200 ms target |
| Phone, Fast-SCNN | 128 ms on 4 CPU threads (≈ 7.8 fps); 309 ms on 1 thread; about 129 MB; GPU delegate not supported by the current model |
| End-to-end | **Not yet measured.** Pre- and post-processing, fusion and audio are still pending |

**Standalone mode currently exceeds the latency budget on inference alone.** End-to-end timing from capture to the end of speech is the deciding test for both modes in Thesis 2.
