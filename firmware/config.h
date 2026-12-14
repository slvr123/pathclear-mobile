// PathClear prototype firmware - configuration
// Board: Seeed Studio XIAO ESP32S3 Sense (camera on the Sense expansion board)
#pragma once

#define FW_VERSION "0.2.0"

// ---------- Wi-Fi ----------
// 0 = glasses join the phone's hotspot (recommended: phone keeps mobile data)
// 1 = glasses create their own Wi-Fi network; phone joins it; glasses IP is 192.168.4.1
#define WIFI_USE_SOFTAP   0
// Fallback only: the app sends the hotspot name and password over BLE (characteristic ...0006),
// which are saved in flash and win over these. Leave these placeholders in commits.
#define WIFI_SSID         "YOUR_PHONE_HOTSPOT_NAME"
#define WIFI_PASSWORD     "YOUR_PHONE_HOTSPOT_PASSWORD"
#define SOFTAP_SSID       "PathClear-Glasses"
#define SOFTAP_PASSWORD   "pathclear123"      // 8 characters minimum

// ---------- Pins (GPIO numbers; header label in the comment) ----------
#define PIN_I2C_SDA   5   // D4 -> VL53L1X SDA
#define PIN_I2C_SCL   6   // D5 -> VL53L1X SCL
#define PIN_I2S_LRC   1   // D0 -> MAX98357A LRC (word select)
#define PIN_I2S_BCLK  2   // D1 -> MAX98357A BCLK (bit clock)
#define PIN_I2S_DIN   4   // D3 -> MAX98357A DIN (audio data)
// D2 (GPIO3) is left free: it is a strapping pin.
// D8, D9, D10 (GPIO7, 8, 9) are left free: the Sense board's SD card slot uses them.

// ---------- Camera ----------
// FRAMESIZE_QVGA 320x240, FRAMESIZE_VGA 640x480, FRAMESIZE_SVGA 800x600
#define CAM_FRAME_SIZE    FRAMESIZE_SVGA
#define CAM_JPEG_QUALITY  12        // 10 (better, larger) .. 63 (worse, smaller)
#define STREAM_MAX_FPS    10        // upper limit; 0 = no limit

// ---------- Time-of-flight sensor ----------
#define TOF_PERIOD_MS            100    // 10 Hz
#define TOF_TIMING_BUDGET_US     33000  // 33 ms
#define TOF_INVALID_MM           0xFFFF // value sent over BLE when there is no valid reading

// ---------- Alerts (standalone mode) ----------
#define DEFAULT_THRESHOLD_MM     1500   // alert distance; the phone can change it over BLE
#define THRESHOLD_MIN_MM         300
#define THRESHOLD_MAX_MM         3500
#define ALERT_CONFIRM_READINGS   3      // consecutive readings inside the threshold before alerting
#define ALERT_EXIT_MARGIN_MM     250    // must move this far beyond the threshold to re-arm
#define ALERT_SUPPRESS_MS        3000   // minimum time between two spoken alerts

// ---------- Mode manager ----------
#define LINK_UP_HOLD_MS          1000   // both links must stay up this long before phone mode
#define LINK_DOWN_HOLD_MS        1000   // a link must stay down this long before standalone mode
// 1 = phone must write phrase ID 0 at least every HEARTBEAT_TIMEOUT_MS or the link counts as lost.
// The Flutter app sends the heartbeat every 500 ms. Set 0 only for bench tests with nRF Connect.
#define PHONE_HEARTBEAT_REQUIRED 1
#define HEARTBEAT_TIMEOUT_MS     2000

// ---------- Audio ----------
#define AUDIO_VOLUME_PERCENT     60     // software volume, 0..100
#define AUDIO_DEFAULT_RATE       16000

// ---------- CPU ----------
// 80 MHz is the lowest clock that supports Wi-Fi. This build has no on-board model,
// so 80 MHz is used in both modes. Raise to 240 when standalone FOMO is added.
#define CPU_FREQ_MHZ             80

// ---------- Phrase IDs (clip file = /clips/NNN.wav, for example /clips/003.wav) ----------
#define PHRASE_HEARTBEAT         0      // no sound; phone keep-alive
#define PHRASE_STANDALONE_MODE   1      // "Standalone mode."
#define PHRASE_PHONE_MODE        2      // "Phone connected mode."
#define PHRASE_OBSTACLE_AHEAD    3      // "Obstacle ahead."
#define PHRASE_NO_ALERTS         4      // "PathClear cannot provide alerts."
// IDs 5..255 are free for phrases the phone triggers (see README).

// ---------- BLE ----------
#define BLE_DEVICE_NAME      "PathClear"
#define BLE_MTU              185   // status text is up to ~120 bytes; notifications carry MTU - 3
#define UUID_SERVICE         "7a1c0001-5f3e-4c8b-9d2a-70617468636c"
#define UUID_CHAR_TOF        "7a1c0002-5f3e-4c8b-9d2a-70617468636c" // notify/read: uint16 LE, millimetres
#define UUID_CHAR_PHRASE     "7a1c0003-5f3e-4c8b-9d2a-70617468636c" // write: 1 byte phrase ID
#define UUID_CHAR_THRESHOLD  "7a1c0004-5f3e-4c8b-9d2a-70617468636c" // read/write: uint16 LE, millimetres
#define UUID_CHAR_STATUS     "7a1c0005-5f3e-4c8b-9d2a-70617468636c" // read/notify: text "mode=..;ip=..;wifi=..;ssid=..;cam=..;tof=..;thr=..;fw=.."
#define UUID_CHAR_HOTSPOT    "7a1c0006-5f3e-4c8b-9d2a-70617468636c" // write: UTF-8 "ssid\npassword", saved in flash
