# Accessibility checklist (manual evidence)

The manual half of the evidence for [ADR 0004](adr/0004-wcag-22-aa-self-assessed-target.md): WCAG 2.2 AA plus AAA 1.4.6, 2.5.5 and 2.3.3, self-assessed.
The automated half is the guideline matrix in `mobile/test/companion_widget_test.dart`.
This file stays blank. To run it, copy it, fill in the copy, and record the results in [android-verification.md](android-verification.md).

Mark each line **Pass**, **Fail** (with a note) or **N/A** (with the reason).

## Run

| Field | Value |
|---|---|
| Date | |
| Build (version name, code, commit) | |
| Emulator (AVD, API, TalkBack version) | |
| Physical phone (model, Android version, API) | |
| Accessibility Scanner version | |
| Tester | |

## Fixed notes

- **1.4.12 text spacing is not tested.** Neither Android nor Flutter offers a user setting for letter, word, line or paragraph spacing, so there is nothing to honour (ADR 0004 "Accepted exceptions").
- **No session `Slider`.** It belongs to the legacy `PathClearApp` shell, which `main.dart` does not launch.
  The Session pages and voice bar that ADR 0004 "Scope" lists are in that shell too, so they are out of scope here.
- **Scope:** the companion app only: welcome, Home, Guidance, Device, Settings (with its Speech page), Processing mode, Device information.
  Diagnostics, Camera, image-model and phone-camera test pages are out of scope.
- **Phone TTS overlap.** Until ADR 0003 (phrase IDs over BLE) is built, the phone speaks demo guidance with Android TTS, which can talk over TalkBack (ADR 0004 "Consequences").
  Checks A2 and A3 cover it.

## Setup

- TalkBack checks: the emulator, TalkBack on, demo controls available (Device > Demo scenarios, shown only when the build has demo controls).
- Font scale: Settings > Accessibility > Display size and text > Font size (Android 14+ scales nonlinearly).
  "Maximum" is the largest step; "200 %" is the 200 % step.
  Where they are the same step (stock Android 14+ tops out at 200 %), run it once and mark the 200 % line "same as maximum".
- Remove animations: Settings > Accessibility > Color and motion > Remove animations.
- High-contrast text: Settings > Accessibility > Display size and text > High contrast text (API 34+).
- Accessibility Scanner: a physical phone, one snapshot per screen, scrolling where the screen scrolls.

## Per screen

Each screen gets the same block.
"Reading order" means swiping right from the top reaches every element in visual order, top to bottom, with nothing skipped or read twice.

### Welcome (first launch, before "Get started")

| # | Check | WCAG | Result |
|---|---|---|---|
| W1 | TalkBack reading order top to bottom: "PathClear" title, subtitle, intro text, demo notice, availability text, "Get started" | 1.3.2, 2.4.3 | |
| W2 | "PathClear" title is announced as a heading | 1.3.1, 2.4.6 | |
| W3 | "Get started" announced with name and role "button" | 4.1.2 | |
| W4 | Font size maximum: no clipped, overlapping or lost text; "Get started" fully visible after scrolling | 1.4.4 | |
| W5 | Font size 200 %: same as W4 | 1.4.4 | |
| W6 | High contrast text on: high-contrast theme in use (secondary text the same colour as body text) | 1.4.6, 1.4.11 | |
| W7 | Accessibility Scanner: suggestions (list, or "none") | 1.4.3, 1.4.6, 2.5.5, 4.1.2 | |

### Home

| # | Check | WCAG | Result |
|---|---|---|---|
| H1 | Reading order: app bar, device card (name, connection, battery), start/pause button, readiness text, mode, guidance and device rows, latest demo message and "Repeat demo message" (once guidance has run), demo notice, nav bar | 1.3.2, 2.4.3 | |
| H2 | Text styled as a heading ("MY DEVICE", "Latest demo message") is announced as a heading; Home has no `SectionTitle`, so expect a Fail unless that changes | 1.3.1, 2.4.6 | |
| H3 | Connection and battery each have their own description, and simulated data is announced as demo | 1.1.1, 4.1.2 | |
| H4 | "Start demo guidance" / "Pause demo guidance": name follows the state, role "button"; disabled when not ready is announced as disabled | 4.1.2 | |
| H5 | Rows "Choose processing mode", "Customize guidance", "Open device status": name and role "button" | 4.1.2 | |
| H6 | Nav bar: each tab announced with name, role "tab", "selected" on Home only, and its position ("1 of 4") | 4.1.2, 1.3.1 | |
| H7 | Latest demo message is **not** spoken on its own when it changes (read only when focused) | 4.1.3 (D10) | |
| H8 | Font size maximum: no clipped, overlapping or lost text in the device card, button, rows or nav labels | 1.4.4 | |
| H9 | Font size 200 %: same as H8 | 1.4.4 | |
| H10 | TalkBack **off** (it also disables the animation), Remove animations on: relaunch the app; the device card appears in place, with no fade or slide | 2.3.3 | |
| H11 | High contrast text on: high-contrast theme in use (card edges and selected tab visible without the soft fill) | 1.4.6, 1.4.11 | |
| H12 | Accessibility Scanner: suggestions | 1.4.3, 1.4.6, 2.5.5, 4.1.2 | |

### Guidance

| # | Check | WCAG | Result |
|---|---|---|---|
| G1 | Reading order: "Guidance" title, subtitle, "Guidance profile" choices, "Alert categories", "Timing & detail", nav bar | 1.3.2, 2.4.3 | |
| G2 | "Guidance" title and each choice group's title announced as headings | 1.3.1, 2.4.6 | |
| G3 | "Guidance profile" options: name, role "radio button", "checked" / "not checked" | 4.1.2 | |
| G4 | "Alert categories" and "Timing & detail" panels: role "button", "expanded" / "collapsed", and the state changes when toggled | 4.1.2 | |
| G5 | Switches (Obstacle, Vehicle, Person alerts; Crosswalk, Path guidance; Distance announcements): name, role "switch", "on" / "off", state changes when toggled | 4.1.2 | |
| G6 | "Message detail", "Alert frequency", "Warning preference" options: name, role "radio button", checked state | 4.1.2 | |
| G7 | Nav bar: "Guidance" is the selected tab | 4.1.2 | |
| G8 | Font size maximum: no clipped or lost text, panels open and scroll | 1.4.4 | |
| G9 | Font size 200 %: same as G8 | 1.4.4 | |
| G10 | High contrast text on: high-contrast theme in use; unselected radio rings and switch tracks still visible | 1.4.6, 1.4.11 | |
| G11 | Accessibility Scanner: suggestions, panels both closed and open | 1.4.3, 1.4.6, 2.5.5, 4.1.2 | |

### Device

| # | Check | WCAG | Result |
|---|---|---|---|
| D1 | Reading order: "Device" title, demo notice, status, "Reconnect demo glasses", "Test demo glasses", "Synchronize demo settings", "Device information", "Demo scenarios", nav bar | 1.3.2, 2.4.3 | |
| D2 | "Device" announced as a heading, and "Demo device scenario" when the panel is open | 1.3.1, 2.4.6 | |
| D3 | Buttons: name and role "button"; disabled ones (for example Synchronize while disconnected) announced as disabled | 4.1.2 | |
| D4 | "Synchronize demo settings" changes to "Synchronizing demo settings..." while it runs | 4.1.2 | |
| D5 | "Demo scenarios" panel (demo-control builds only): expanded / collapsed; "Demo device scenario" options with radio role and checked state | 4.1.2 | |
| D6 | Nav bar: "Device" is the selected tab | 4.1.2 | |
| D7 | Font size maximum: no clipped or lost text | 1.4.4 | |
| D8 | Font size 200 %: same as D7 | 1.4.4 | |
| D9 | High contrast text on: high-contrast theme in use; outlined button borders visible | 1.4.6, 1.4.11 | |
| D10 | Accessibility Scanner: suggestions | 1.4.3, 1.4.6, 2.5.5, 4.1.2 | |

### Settings

| # | Check | WCAG | Result |
|---|---|---|---|
| S1 | Reading order: "Settings" title, "Speech" row with its value, "Dark appearance", "TEST THE MODEL", the two test rows, note, "About this prototype", nav bar | 1.3.2, 2.4.3 | |
| S2 | "Settings" announced as a heading; "TEST THE MODEL" is styled as one but is plain text, so expect a Fail unless that changes | 1.3.1, 2.4.6 | |
| S3 | "Dark appearance": name, role "switch", on / off | 4.1.2 | |
| S4 | "Speech", "Test model with an image", "Test with phone camera": name, value and role "button" | 4.1.2 | |
| S5 | "About this prototype" panel: expanded / collapsed | 4.1.2 | |
| S6 | Nav bar: "Settings" is the selected tab | 4.1.2 | |
| S7 | Font size maximum: no clipped or lost text | 1.4.4 | |
| S8 | Font size 200 %: same as S7 | 1.4.4 | |
| S9 | High contrast text on: high-contrast theme in use; "Dark appearance" on also gives the high-contrast dark theme | 1.4.6, 1.4.11 | |
| S10 | Accessibility Scanner: suggestions | 1.4.3, 1.4.6, 2.5.5, 4.1.2 | |

### Speech (from Settings)

| # | Check | WCAG | Result |
|---|---|---|---|
| T1 | Reading order: app bar with back button and "Speech" title, the three switches, "Speech speed" options, "Test speech output", note | 1.3.2, 2.4.3 | |
| T2 | "Speech speed" announced as a heading | 1.3.1, 2.4.6 | |
| T3 | Back button named "Back" with role "button"; focus returns to the "Speech" row on Settings after closing | 4.1.2, 2.4.3 | |
| T4 | Switches ("Speak demo guidance", "Use phone speaker for demo speech", "Avoid speech overlap with TalkBack"): name, role "switch", on / off; the phone-speaker description is read with it | 4.1.2 | |
| T5 | "Speech speed" options ("Slower", "Standard speed", "Faster", and "Saved speech speed" when another value is saved): radio role and checked state | 4.1.2 | |
| T6 | "Test speech output": name and role "button" | 4.1.2 | |
| T7 | Font size maximum: no clipped or lost text | 1.4.4 | |
| T8 | Font size 200 %: same as T7 | 1.4.4 | |
| T9 | High contrast text on: high-contrast theme in use; switch tracks, radio rings and the outlined button border visible | 1.4.6, 1.4.11 | |
| T10 | Accessibility Scanner: suggestions | 1.4.3, 1.4.6, 2.5.5, 4.1.2 | |

### Processing mode (from Home)

| # | Check | WCAG | Result |
|---|---|---|---|
| P1 | Reading order: app bar with back button and title, "Processing mode" title and subtitle, demo notice, "Mode preference" options, "Current processing" card, closing text | 1.3.2, 2.4.3 | |
| P2 | "Processing mode" and "Mode preference" announced as headings | 1.3.1, 2.4.6 | |
| P3 | Back button named "Back" with role "button"; focus lands on the page after opening and back on Home after closing | 4.1.2, 2.4.3 | |
| P4 | Options: name, radio role, checked state; each option's description is read with it | 4.1.2 | |
| P5 | Font size maximum: no clipped or lost text | 1.4.4 | |
| P6 | Font size 200 %: same as P5 | 1.4.4 | |
| P7 | High contrast text on: high-contrast theme in use; unselected radio rings visible | 1.4.6, 1.4.11 | |
| P8 | Accessibility Scanner: suggestions | 1.4.3, 1.4.6, 2.5.5, 4.1.2 | |

### Device information (from Device)

| # | Check | WCAG | Result |
|---|---|---|---|
| I1 | Reading order: app bar with back button and title, "Integration status", demo notice, each status label followed by its value, closing text | 1.3.2, 2.4.3 | |
| I2 | "Integration status" announced as a heading | 1.3.1, 2.4.6 | |
| I3 | Back button named "Back" with role "button"; focus returns to "Device information" on Device after closing | 4.1.2, 2.4.3 | |
| I4 | Font size maximum: no clipped or lost text | 1.4.4 | |
| I5 | Font size 200 %: same as I4 | 1.4.4 | |
| I6 | High contrast text on: high-contrast theme in use | 1.4.6 | |
| I7 | Accessibility Scanner: suggestions | 1.4.3, 1.4.6, 2.5.5, 4.1.2 | |

## Status announcements (4.1.3)

Trigger each event with the demo controls while the named screen is open, without moving TalkBack focus.
Each cell evidences 4.1.3 and passes when TalkBack speaks the event **once**, politely (after what it is reading), without moving focus.
Battery low is 20 % or below: 21 % → 20 % speaks, 20 % → 15 % stays silent, 15 % → 25 % → 20 % speaks again.

| Event | Home | Guidance | Device | Settings | Speech | Processing mode | Device information |
|---|---|---|---|---|---|---|---|
| Processing mode changed | | | | | | | |
| Glasses disconnected | | | | | | | |
| Glasses reconnected | | | | | | | |
| Demo guidance started | | | | | | | |
| Demo guidance stopped | | | | | | | |
| Battery low | | | | | | | |
| Error (pairing, permission or save failed) | | | | | | | |

| # | Check | WCAG | Result |
|---|---|---|---|
| A1 | While demo guidance runs, TalkBack speaks no individual guidance message on any screen | 4.1.3 (D10) | |
| A2 | Settings > Speech > "Avoid speech overlap with TalkBack" on, demo guidance running: trigger each event while the phone is speaking a demo message. Note whether TalkBack speaks over it | 4.1.3 (ADR 0004 "Consequences") | |
| A3 | Same as A2 with the switch off | 4.1.3 (ADR 0004 "Consequences") | |

## Accessibility Scanner summary

Evidences 1.4.3, 1.4.6, 2.5.5 and 4.1.2 on the physical phone.

| Screen | Android version | Suggestions (count and type) | Accepted or fixed |
|---|---|---|---|
| Welcome | | | |
| Home | | | |
| Guidance | | | |
| Device | | | |
| Settings | | | |
| Speech | | | |
| Processing mode | | | |
| Device information | | | |
