# Fast-SCNN on the phone, and the same FOMO detector in both modes

Segmentation uses Fast-SCNN (about 1.16 M parameters) on the phone. It cannot fit on the ESP32-CAM: one 512×1024 input frame alone is 1.5 MB. Detection uses FOMO v2 on **both** the phone and the glasses, even though SSDLite-MobileNetV2 scored a higher F1 on Cityscapes (0.621 against 0.498).

Running one detector in both modes means an object gets the same alert before and after a mode switch, there is only one detector to train and validate, and the capability tiers can be ablated cleanly. That consistency was judged worth the lower accuracy on the phone.

## Considered options

The candidate detectors were SSDLite-MobileNetV2, YOLO-FastestV2, ESPDet-Pico, YOLO11n and FOMO v2. FOMO v2 was the cheapest (16.3 M MACs, a 70.7 KB INT8 file) and lies on the accuracy-cost Pareto front. Details are in [model selection](../design/model-selection.md).
