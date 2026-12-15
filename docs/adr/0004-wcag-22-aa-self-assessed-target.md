# The companion app targets WCAG 2.2 AA plus three AAA criteria, self-assessed

The companion app's screens are held to **WCAG 2.2 AA**, plus three AAA criteria:
- **1.4.6**: text contrast of 7:1, or 4.5:1 for large text.
- **2.5.5**: touch targets of at least 44 px. The 48 dp targets already meet this.
- **2.3.3**: the system "Remove animations" setting is honoured.

The thesis states this as "self-assessed against WCAG 2.2 AA using the WCAG2ICT mapping". It is not a formal conformance claim: WCAG2ICT says a native app cannot formally conform to it. The evidence is:
- Flutter guideline matchers on every in-scope screen (tap target, labeled tap target, AAA text contrast) in light, dark and high contrast, at 2.0 text scale.
- A TalkBack checklist run on the emulator.
- Accessibility Scanner on a physical phone.

This is a compliance pass, not a redesign: the current look stays, and only what fails changes.

## Scope

- **In scope:** what `main.dart` launches: the companion shell (welcome, app bar, nav bar), Home, Guidance preferences, Device, Settings and Processing mode. These are everything a participant can reach.
- **Out of scope:**
  - The developer tools: Diagnostics, Camera and the Image-model test page.
  - The legacy `PathClearApp` shell, which `main.dart` does not launch, with its Session pages and voice bar.
- **The glasses' audio is out of scope.** It is not phone UI, and `docs/design/` governs its wording and timing. Alerts and mode announcements are not part of the claim. The phone's own visual and TalkBack mirror of glasses events *is* in scope (4.1.3).

When needs conflict, the blind TalkBack participant comes first, the low-vision participant second, and a sighted helper third.

## Considered and rejected

- **A colour palette for each visual impairment** (protanopia, tritanopia and so on). Android's color correction and inversion already do this across every app, and an in-app palette could fight them. Meeting 1.4.1 (no information by colour alone) makes colour blindness moot. Every extra palette would also multiply the contrast tests and TalkBack checks. Instead there is a single **high-contrast variant** (`highContrastTheme` and `highContrastDarkTheme`), chosen by the OS setting. Flutter reports that setting only on Android API 34+. An in-app switch is added only if the test phone is older.
- **Full AAA.** It is not required, and most of it does not apply. 2.2.4 (postponing interruptions) is skipped: safety alerts are the emergency case it exempts, and the phone has no other interruptions.

## Accepted exceptions

- **1.4.11 non-text contrast** applies only where a border is the sole cue for a control. Outlines on non-interactive cards are decoration. The selected nav tab gets a non-colour cue, so its indicator can stay below 3:1.
- **1.4.12 text spacing** is a platform limitation. Neither Android nor Flutter offers a user setting for spacing, so there is nothing to honour.
- **1.4.4 resize text** is required at 2.0. 3.0 is best effort.

## Consequences

- Individual alerts are never mirrored into a TalkBack live region, so two voices don't speak at once. Mode changes, link loss or recovery, guidance start or stop, battery low and errors are announced politely.
- Until ADR 0003 (phrase IDs over BLE, not written yet) is built, the phone itself speaks alerts with Android TTS, which can overlap TalkBack. That collision belongs to the TalkBack checklist, not to this ADR.
- New screens inherit the target. A screen added to the participant path must pass the same matchers before it ships.
