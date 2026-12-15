# Dual-mode operation with automatic standalone fallback

PathClear runs in phone-connected mode when both the Wi-Fi and BLE links are up, and falls back automatically to an on-glasses standalone mode when either link drops. The alternative was to require the phone. We rejected it because users travel alone, and a complete loss of warnings mid-route is itself a safety hazard. Interviewed users also preferred keeping the phone stowed in public.

## Consequences

- The glasses must hold their own model (int8 FOMO), the clip library and a copy of the alert threshold.
- The ESP32 clock changes between 80 and 240 MHz whenever the mode changes.
- Every mode change must be announced, and alerts must never be issued from data that went stale before a link loss.
- Standalone mode currently exceeds the latency budget (FOMO takes 2.21 s per frame), so it remains open work for Thesis 2.
