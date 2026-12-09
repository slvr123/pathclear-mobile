# Overview

Source: *PathClear: An Intelligent Multimodal Wearable System for Outdoor Mobility Assistance of Visually Impaired Individuals*, Chapters 1–3 (CS 307 Thesis 1, TIP Quezon City, November 2026). The terms used here are defined in [CONTEXT.md](../../CONTEXT.md).

## Problem

Philippine sidewalks are narrowed or blocked by poles, parked vehicles, vending stalls and other pedestrians, and the white cane finds these obstacles only on contact. Existing electronic travel aids have three common weaknesses:

- **Single-sensor ranging is unreliable.** Ultrasonic sensors in particular give false alarms and say nothing about *what* the obstacle is.
- **Dense depth sensing is too expensive.** Lidar and stereo depth cameras are priced beyond most users.
- **Connectivity dependence.** Some aids need a phone or a server, and they go silent when that connection drops.

Public datasets such as Cityscapes are vehicle-viewpoint and foreign. They have no stairs, crosswalk or uneven-pavement class.

Field consultation shaped the scope. The study consulted DSWD-NVRC, Balikatan (blind massage therapists) and a roving optometrist. Their findings:

- Commuting to work is the main daily challenge, and road crossing is its hardest part.
- Curbs and stairs are already handled by cane technique.
- Tactile paving is inconsistently present.
- Users are wary of handling a phone visibly in public.

## Objectives

1. **Build low-cost smart glasses.** The hardware is a NoIR ESP32-CAM with an 850 nm illuminator, VL53L1X ToF sensor(s), a BH1750 light sensor, a speaker and amplifier, and a LiPo battery. The glasses work in phone-connected and standalone modes.
2. **Develop a sensor fusion algorithm** combining ToF ranging, Fast-SCNN segmentation and FOMO detection.
3. **Build a Philippine head-level dataset** of 500 annotated NoIR images: at least 300 daylight and 200 infrared, taken at four outdoor NCR sites plus indoor public sites.
4. **Evaluate against ISO/IEC 25010** (Functional Suitability, Performance Efficiency, Interaction Capability, Reliability and Safety). The evaluation uses an IT/non-IT survey, technical tests and an obstacle course with visually impaired participants.

## What PathClear does

- Warns of obstacles **before contact**, stating their category, distance and direction.
- Reports the **direction of walkable ground** (phone-connected mode only).
- Reports **crosswalk presence and the user's alignment** (phone-connected mode only).
- Keeps warning, at reduced capability, when the phone is unavailable. See [operating modes](operating-modes.md).
- Speaks only on events, so the user can still hear traffic.

## What PathClear does not do

- **No wayfinding:** no routes, GPS, mapping, localisation or destinations.
- **No crossing decisions:** it does not read traffic signals, predict vehicles or instruct the user to cross.
- **No step-height guidance or shorelining guidance.**
- **Nothing outside the forward sector**, and nothing outside the class sets.
- **No haptics.** Audio is the only output channel.
- **No cloud.** All inference happens on the user's own devices.
- **Not a cane replacement by assumption.** Whether it can reduce reliance on the cane is a research question.
- **The absence of alerts is never to be read as the absence of hazards.**

## Delimitations

- **Platform:** Android only (the manuscript specifies Android 14+ with hardware acceleration). No iOS. Latency results are specific to the single test phone.
- **Environment:** primarily outdoor pedestrian travel. Indoor public spaces (entrances, stations, malls) are supported secondarily. Familiar home environments are excluded.
- **Weather:** dry weather only, because the enclosure is not water-rated. Heat and bright sun are *in* scope; reduced ToF range in sunlight is measured, not avoided.
- **Dataset:** collected at purposively chosen NCR sites, so it is not nationally representative and class frequencies do not reflect real prevalence. Tactile paving is deferred to Thesis 2.
- **Camera:** imagery is infrared-inclusive in all conditions. No colour correction is applied, and results do not generalise to standard RGB cameras.
- **Standalone mode:** bounded by ESP32-CAM memory, compute and power. Moving to an ESP32-S3 is future work.
- **Participants:** 15 visually impaired adults, in single-session trials. There are no clinical or longitudinal trials.
