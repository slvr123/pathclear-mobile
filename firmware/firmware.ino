// PathClear prototype firmware
// Board: Seeed Studio XIAO ESP32S3 Sense + VL53L1X + MAX98357A + 8 ohm speaker
//
// What this build does:
//   - Streams camera JPEG frames over Wi-Fi          (http://<ip>:81/stream)
//   - Sends the VL53L1X distance to the phone over BLE (10 times per second)
//   - Plays a stored audio clip when the phone writes a phrase ID over BLE
//   - Standalone mode: speaks "Obstacle ahead" from the distance sensor alone
//   - Mode manager: boots standalone, enters phone mode when Wi-Fi AND BLE are up,
//     returns to standalone when either link is lost, announces every change
//
// Not in this build yet: on-board FOMO detection, BH1750 light sensor, IR illuminator.
//
// Arduino IDE: Board "XIAO_ESP32S3", PSRAM "OPI PSRAM", USB CDC On Boot "Enabled",
// Partition Scheme "Default with spiffs (3MB APP/1.5MB SPIFFS)". Library: "VL53L1X" by Pololu.

#include "config.h"
#include "modules.h"
#include <Preferences.h>

enum Mode : uint8_t { MODE_STANDALONE = 0, MODE_PHONE = 1 };

static Mode mode = MODE_STANDALONE;
static Preferences prefs;
static uint16_t thresholdMm = DEFAULT_THRESHOLD_MM;

static bool linkRaw = false;
static uint32_t linkChangedAt = 0;

static uint16_t lastMm = TOF_INVALID_MM;
static bool lastValid = false;
static uint32_t lastTofRetry = 0;
static bool tofFailureAnnounced = false;

static bool inHazard = false;
static uint8_t insideCount = 0;
static uint32_t lastAlertAt = 0;
static uint32_t lastStatusAt = 0;

static void publishStatus() {
  String s = String("mode=") + (mode == MODE_PHONE ? "phone" : "standalone") + ";ip=" + wifiIp() + ";wifi=" + (wifiLinkUp() ? "up" : "down") +
             ";ssid=" + wifiSsid() + ";cam=" + (cameraReady() ? "ok" : "fail") + ";tof=" + (tofOk() ? "ok" : "fail") + ";thr=" + thresholdMm + ";fw=" FW_VERSION;
  bleSetStatus(s);
}

static void switchMode(Mode m) {
  if (m == mode) return;
  mode = m;
  audioFlush();   // nothing decided before the switch may be spoken after it
  inHazard = false;
  insideCount = 0;
  audioPlay(mode == MODE_PHONE ? PHRASE_PHONE_MODE : PHRASE_STANDALONE_MODE);
  Serial.printf("[mode] %s\n", mode == MODE_PHONE ? "PHONE-CONNECTED" : "STANDALONE");
  publishStatus();
}

static bool phoneLinkUp() {
  bool up = bleConnected() && wifiLinkUp();
#if PHONE_HEARTBEAT_REQUIRED
  up = up && (millis() - bleLastHeartbeatMs() < HEARTBEAT_TIMEOUT_MS);
#endif
  return up;
}

// Standalone alert: speak once when an object enters the alert distance.
static void standaloneAlert(uint16_t mm, bool valid) {
  bool inside = valid && mm < thresholdMm;
  bool clearlyOutside = !valid || mm > thresholdMm + ALERT_EXIT_MARGIN_MM;
  if (inside) {
    if (insideCount < 255) insideCount++;
  } else {
    insideCount = 0;
    if (clearlyOutside) inHazard = false;
  }
  if (!inHazard && insideCount >= ALERT_CONFIRM_READINGS) {
    inHazard = true;
    uint32_t now = millis();
    if (lastAlertAt == 0 || now - lastAlertAt >= ALERT_SUPPRESS_MS) {
      lastAlertAt = now;
      audioPlay(PHRASE_OBSTACLE_AHEAD);
      Serial.printf("[alert] obstacle at %u mm\n", mm);
    }
  }
}

static void printStatus() {
  Serial.printf("[status] mode=%s ble=%s heartbeat=%s wifi=%s ip=%s cam=%s tof=%s last=%u mm amp=%s thr=%u mm heap=%u\n",
                mode == MODE_PHONE ? "phone" : "standalone", bleConnected() ? "connected" : "advertising",
                bleConnected() && millis() - bleLastHeartbeatMs() < HEARTBEAT_TIMEOUT_MS ? "ok" : "none", wifiLinkUp() ? "up" : "down",
                wifiIp().c_str(), cameraReady() ? "ok" : "fail", tofOk() ? "ok" : "fail", lastValid ? lastMm : 0, audioBusy() ? "playing" : "idle",
                thresholdMm, (unsigned)ESP.getFreeHeap());
}

static void handleSerial() {
  if (!Serial.available()) return;
  String line = Serial.readStringUntil('\n');
  line.trim();
  if (line.startsWith("p")) {
    audioPlay((uint8_t)line.substring(1).toInt());
  } else if (line.startsWith("t")) {
    thresholdMm = constrain(line.substring(1).toInt(), THRESHOLD_MIN_MM, THRESHOLD_MAX_MM);
    prefs.putUShort("thr", thresholdMm);
    Serial.printf("threshold = %u mm\n", thresholdMm);
  } else if (line == "s") {
    printStatus();
  } else {
    Serial.println("commands: s = status, p<N> = play phrase N, t<mm> = set threshold");
  }
}

void setup() {
  Serial.begin(115200);
  delay(300);
  setCpuFrequencyMhz(CPU_FREQ_MHZ);
  Serial.println("\nPathClear prototype firmware " FW_VERSION);

  prefs.begin("pathclear", false);
  thresholdMm = constrain(prefs.getUShort("thr", DEFAULT_THRESHOLD_MM), THRESHOLD_MIN_MM, THRESHOLD_MAX_MM);

  audioBegin();
  cameraBegin();
  bool tof = tofBegin();
  wifiBegin();
  bleBegin(thresholdMm);
  webBegin();

  audioPlay(PHRASE_STANDALONE_MODE);        // boot is always standalone, and it is announced
  if (!tof) { audioPlay(PHRASE_NO_ALERTS); tofFailureAnnounced = true; }
  publishStatus();
}

void loop() {
  uint32_t now = millis();

  // --- distance sensor ---
  uint16_t mm; bool valid;
  if (tofPoll(mm, valid)) {
    lastMm = mm; lastValid = valid;
    bleNotifyTof(mm);
    if (mode == MODE_STANDALONE) standaloneAlert(mm, valid);
  }
  if (!tofOk() && now - lastTofRetry > 5000) {
    lastTofRetry = now;
    if (tofBegin()) {
      tofFailureAnnounced = false;
    } else if (!tofFailureAnnounced && mode == MODE_STANDALONE) {
      audioPlay(PHRASE_NO_ALERTS);
      tofFailureAnnounced = true;
    }
    publishStatus();
  }

  // --- mode manager ---
  bool up = phoneLinkUp();
  if (up != linkRaw) { linkRaw = up; linkChangedAt = now; }
  if (mode == MODE_STANDALONE && linkRaw && now - linkChangedAt >= LINK_UP_HOLD_MS) switchMode(MODE_PHONE);
  if (mode == MODE_PHONE && !linkRaw && now - linkChangedAt >= LINK_DOWN_HOLD_MS) switchMode(MODE_STANDALONE);

  // --- threshold written by the phone ---
  uint16_t newThr;
  if (bleTakeNewThreshold(newThr)) {
    thresholdMm = newThr;
    prefs.putUShort("thr", thresholdMm);   // survives power-off, so it applies in standalone mode too
    Serial.printf("[ble] threshold = %u mm\n", thresholdMm);
    publishStatus();
  }

  // --- hotspot details written by the phone ---
  String ssid, password;
  if (bleTakeHotspot(ssid, password)) wifiSetCredentials(ssid, password);

  // Publish soon after any link change so the app learns the IP without waiting 5 s.
  static bool lastWifi = false;
  if (wifiLinkUp() != lastWifi) { lastWifi = !lastWifi; publishStatus(); }

  if (now - lastStatusAt > 5000) { lastStatusAt = now; publishStatus(); printStatus(); }
  handleSerial();
  delay(5);
}
