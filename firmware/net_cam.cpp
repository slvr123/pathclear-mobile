// Camera, Wi-Fi and the small web server (video stream, snapshot, clip upload).
#include "config.h"
#include "modules.h"
#include <WiFi.h>
#include <LittleFS.h>
#include <Preferences.h>
#include "esp_camera.h"
#include "esp_http_server.h"

// XIAO ESP32S3 Sense camera connector pins
#define CAM_PIN_PWDN  -1
#define CAM_PIN_RESET -1
#define CAM_PIN_XCLK  10
#define CAM_PIN_SIOD  40
#define CAM_PIN_SIOC  39
#define CAM_PIN_Y9    48
#define CAM_PIN_Y8    11
#define CAM_PIN_Y7    12
#define CAM_PIN_Y6    14
#define CAM_PIN_Y5    16
#define CAM_PIN_Y4    18
#define CAM_PIN_Y3    17
#define CAM_PIN_Y2    15
#define CAM_PIN_VSYNC 38
#define CAM_PIN_HREF  47
#define CAM_PIN_PCLK  13

static bool cameraOk = false;

bool cameraReady() { return cameraOk; }

bool cameraBegin() {
  camera_config_t c = {};
  c.ledc_channel = LEDC_CHANNEL_0;
  c.ledc_timer = LEDC_TIMER_0;
  c.pin_d0 = CAM_PIN_Y2; c.pin_d1 = CAM_PIN_Y3; c.pin_d2 = CAM_PIN_Y4; c.pin_d3 = CAM_PIN_Y5;
  c.pin_d4 = CAM_PIN_Y6; c.pin_d5 = CAM_PIN_Y7; c.pin_d6 = CAM_PIN_Y8; c.pin_d7 = CAM_PIN_Y9;
  c.pin_xclk = CAM_PIN_XCLK; c.pin_pclk = CAM_PIN_PCLK;
  c.pin_vsync = CAM_PIN_VSYNC; c.pin_href = CAM_PIN_HREF;
  c.pin_sccb_sda = CAM_PIN_SIOD; c.pin_sccb_scl = CAM_PIN_SIOC;
  c.pin_pwdn = CAM_PIN_PWDN; c.pin_reset = CAM_PIN_RESET;
  c.xclk_freq_hz = 20000000;
  c.pixel_format = PIXFORMAT_JPEG;
  c.frame_size = CAM_FRAME_SIZE;
  c.jpeg_quality = CAM_JPEG_QUALITY;
  c.grab_mode = CAMERA_GRAB_LATEST;      // always send the newest frame, never a stale one
  if (psramFound()) {
    c.fb_location = CAMERA_FB_IN_PSRAM;
    c.fb_count = 2;
  } else {
    Serial.println("[cam] PSRAM not found - set Tools > PSRAM > OPI PSRAM. Falling back to QVGA.");
    c.fb_location = CAMERA_FB_IN_DRAM;
    c.fb_count = 1;
    c.frame_size = FRAMESIZE_QVGA;
    c.grab_mode = CAMERA_GRAB_WHEN_EMPTY;
  }
  esp_err_t err = esp_camera_init(&c);
  cameraOk = (err == ESP_OK);
  if (!cameraOk) {
    Serial.printf("[cam] init failed 0x%x - reseat the camera ribbon and the Sense board\n", err);
    return false;
  }
  sensor_t *s = esp_camera_sensor_get();
  Serial.printf("[cam] ok: sensor PID 0x%x, frame size %d, %d frame buffers in %s\n", s ? s->id.PID : 0, c.frame_size, c.fb_count,
                c.fb_location == CAMERA_FB_IN_PSRAM ? "PSRAM" : "DRAM");
  return true;
}

// Runs on the Wi-Fi event task. Repeated identical disconnect reasons are printed once.
static void wifiEvent(arduino_event_id_t e, arduino_event_info_t info) {
  static uint8_t lastReason = 0;
  switch (e) {
    case ARDUINO_EVENT_WIFI_STA_CONNECTED: Serial.printf("[wifi] associated with %s\n", WiFi.SSID().c_str()); break;
    case ARDUINO_EVENT_WIFI_STA_GOT_IP:
      lastReason = 0;
      Serial.printf("[wifi] connected, ip %s, rssi %d dBm\n", IPAddress(info.got_ip.ip_info.ip.addr).toString().c_str(), WiFi.RSSI());
      break;
    case ARDUINO_EVENT_WIFI_STA_DISCONNECTED: {
      uint8_t r = info.wifi_sta_disconnected.reason;
      if (r == lastReason) break;
      lastReason = r;
      const char *hint = r == WIFI_REASON_NO_AP_FOUND ? " - hotspot not found: wrong name, off, or 5 GHz only (ESP32-S3 needs 2.4 GHz)"
                       : (r == WIFI_REASON_AUTH_FAIL || r == WIFI_REASON_4WAY_HANDSHAKE_TIMEOUT || r == WIFI_REASON_HANDSHAKE_TIMEOUT) ? " - wrong password?"
                       : "";
      Serial.printf("[wifi] disconnected, reason %u%s\n", r, hint);
      break;
    }
    case ARDUINO_EVENT_WIFI_AP_STACONNECTED: Serial.println("[wifi] phone joined the glasses network"); break;
    case ARDUINO_EVENT_WIFI_AP_STADISCONNECTED: Serial.println("[wifi] phone left the glasses network"); break;
    default: break;
  }
}

void wifiBegin() {
  WiFi.onEvent(wifiEvent);
#if WIFI_USE_SOFTAP
  WiFi.mode(WIFI_AP);
  WiFi.softAP(SOFTAP_SSID, SOFTAP_PASSWORD);
  Serial.printf("[wifi] SoftAP \"%s\" up at %s\n", SOFTAP_SSID, WiFi.softAPIP().toString().c_str());
#else
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  Preferences p;
  p.begin("wifi", true);
  String ssid = p.getString("ssid", WIFI_SSID), password = p.getString("pw", WIFI_PASSWORD);
  p.end();
  if (ssid == WIFI_SSID) Serial.println("[wifi] no hotspot saved yet - send it from the app's Device tab over BLE");
  Serial.printf("[wifi] joining \"%s\"\n", ssid.c_str());   // never print the password
  WiFi.begin(ssid.c_str(), password.c_str());
#endif
  WiFi.setSleep(true);   // modem sleep; required when Wi-Fi and BLE run together
}

bool wifiLinkUp() {
#if WIFI_USE_SOFTAP
  return WiFi.softAPgetStationNum() > 0;
#else
  return WiFi.status() == WL_CONNECTED;
#endif
}

String wifiIp() {
#if WIFI_USE_SOFTAP
  return WiFi.softAPIP().toString();
#else
  return WiFi.status() == WL_CONNECTED ? WiFi.localIP().toString() : String("0.0.0.0");
#endif
}

String wifiSsid() {
#if WIFI_USE_SOFTAP
  return SOFTAP_SSID;
#else
  return WiFi.SSID();
#endif
}

void wifiSetCredentials(const String &ssid, const String &password) {
#if WIFI_USE_SOFTAP
  Serial.println("[wifi] SoftAP build: hotspot details ignored");
#else
  Preferences p;
  p.begin("wifi", false);
  p.putString("ssid", ssid);
  p.putString("pw", password);
  p.end();
  WiFi.disconnect();
  WiFi.begin(ssid.c_str(), password.c_str());
  Serial.printf("[wifi] new hotspot from the app saved, joining \"%s\"\n", ssid.c_str());
#endif
}

// ---------------- HTTP handlers ----------------
#define BOUNDARY "pathclearframe"

static esp_err_t streamHandler(httpd_req_t *req) {
  if (!cameraOk) return httpd_resp_send_err(req, HTTPD_500_INTERNAL_SERVER_ERROR, "camera not available");
  httpd_resp_set_type(req, "multipart/x-mixed-replace;boundary=" BOUNDARY);
  httpd_resp_set_hdr(req, "Access-Control-Allow-Origin", "*");
  char part[96];
  esp_err_t res = ESP_OK;
  uint32_t frames = 0;
  Serial.println("[cam] stream client connected");
  while (res == ESP_OK) {
    uint32_t t0 = millis();
    camera_fb_t *fb = esp_camera_fb_get();
    if (!fb) { Serial.println("[cam] frame capture failed"); res = ESP_FAIL; break; }
    frames++;
    int n = snprintf(part, sizeof(part), "\r\n--" BOUNDARY "\r\nContent-Type: image/jpeg\r\nContent-Length: %u\r\n\r\n", (unsigned)fb->len);
    res = httpd_resp_send_chunk(req, part, n);
    if (res == ESP_OK) res = httpd_resp_send_chunk(req, (const char *)fb->buf, fb->len);
    esp_camera_fb_return(fb);
#if STREAM_MAX_FPS > 0
    uint32_t spent = millis() - t0, period = 1000 / STREAM_MAX_FPS;
    if (spent < period) delay(period - spent);
#endif
  }
  Serial.printf("[cam] stream client left after %u frames\n", (unsigned)frames);
  return res;
}

static esp_err_t captureHandler(httpd_req_t *req) {
  if (!cameraOk) return httpd_resp_send_err(req, HTTPD_500_INTERNAL_SERVER_ERROR, "camera not available");
  camera_fb_t *fb = esp_camera_fb_get();
  if (!fb) { Serial.println("[cam] snapshot capture failed"); return httpd_resp_send_err(req, HTTPD_500_INTERNAL_SERVER_ERROR, "capture failed"); }
  httpd_resp_set_type(req, "image/jpeg");
  esp_err_t res = httpd_resp_send(req, (const char *)fb->buf, fb->len);
  esp_camera_fb_return(fb);
  return res;
}

static int queryId(httpd_req_t *req) {
  char q[32], v[8];
  if (httpd_req_get_url_query_str(req, q, sizeof(q)) != ESP_OK) return -1;
  if (httpd_query_key_value(q, "id", v, sizeof(v)) != ESP_OK) return -1;
  int id = atoi(v);
  return (id >= 1 && id <= 255) ? id : -1;
}

// POST /clip?id=N with the WAV file as the request body
static esp_err_t clipUploadHandler(httpd_req_t *req) {
  int id = queryId(req);
  if (id < 0) return httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, "use /clip?id=1..255");
  size_t freeBytes = LittleFS.totalBytes() - LittleFS.usedBytes();
  if (req->content_len == 0 || req->content_len + 8192 > freeBytes) return httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, "empty body or not enough flash space");
  char path[24];
  snprintf(path, sizeof(path), "/clips/%03d.wav", id);
  File f = LittleFS.open(path, "w");
  if (!f) return httpd_resp_send_err(req, HTTPD_500_INTERNAL_SERVER_ERROR, "cannot open file");
  static char buf[1024];
  size_t remaining = req->content_len;
  while (remaining > 0) {
    int r = httpd_req_recv(req, buf, min(remaining, sizeof(buf)));
    if (r == HTTPD_SOCK_ERR_TIMEOUT) continue;
    if (r <= 0) { f.close(); LittleFS.remove(path); return ESP_FAIL; }
    f.write((const uint8_t *)buf, r);
    remaining -= r;
  }
  f.close();
  char msg[64];
  snprintf(msg, sizeof(msg), "saved %s (%u bytes)\n", path, (unsigned)req->content_len);
  return httpd_resp_sendstr(req, msg);
}

static esp_err_t clipsListHandler(httpd_req_t *req) {
  String out = "Clips in flash:\n";
  File dir = LittleFS.open("/clips");
  for (File f = dir.openNextFile(); f; f = dir.openNextFile()) out += String(f.name()) + "  " + f.size() + " bytes\n";
  out += "Free: " + String((LittleFS.totalBytes() - LittleFS.usedBytes()) / 1024) + " KB\n";
  httpd_resp_set_type(req, "text/plain");
  return httpd_resp_sendstr(req, out.c_str());
}

static esp_err_t playHandler(httpd_req_t *req) {
  int id = queryId(req);
  if (id < 0) return httpd_resp_send_err(req, HTTPD_400_BAD_REQUEST, "use /play?id=1..255");
  audioPlay((uint8_t)id);
  return httpd_resp_sendstr(req, "playing\n");
}

static esp_err_t indexHandler(httpd_req_t *req) {
  String ip = wifiIp();
  String html = "<h3>PathClear glasses</h3><p><a href='http://" + ip + ":81/stream'>Video stream</a> | "
                "<a href='/capture'>Snapshot</a> | <a href='/clips'>Clip list</a> | <a href='/play?id=3'>Play clip 3</a></p>"
                "<p>Upload a clip: <code>curl --data-binary @003.wav \"http://" + ip + "/clip?id=3\"</code></p>";
  httpd_resp_set_type(req, "text/html");
  return httpd_resp_sendstr(req, html.c_str());
}

void webBegin() {
  httpd_config_t cfg = HTTPD_DEFAULT_CONFIG();
  cfg.server_port = 80;
  httpd_handle_t main = nullptr;
  if (httpd_start(&main, &cfg) == ESP_OK) {
    static const httpd_uri_t uIndex = { .uri = "/", .method = HTTP_GET, .handler = indexHandler, .user_ctx = nullptr };
    static const httpd_uri_t uCap = { .uri = "/capture", .method = HTTP_GET, .handler = captureHandler, .user_ctx = nullptr };
    static const httpd_uri_t uClips = { .uri = "/clips", .method = HTTP_GET, .handler = clipsListHandler, .user_ctx = nullptr };
    static const httpd_uri_t uPlay = { .uri = "/play", .method = HTTP_GET, .handler = playHandler, .user_ctx = nullptr };
    static const httpd_uri_t uUp = { .uri = "/clip", .method = HTTP_POST, .handler = clipUploadHandler, .user_ctx = nullptr };
    httpd_register_uri_handler(main, &uIndex);
    httpd_register_uri_handler(main, &uCap);
    httpd_register_uri_handler(main, &uClips);
    httpd_register_uri_handler(main, &uPlay);
    httpd_register_uri_handler(main, &uUp);
  }
  // The stream never returns while a viewer is connected, so it gets its own server on port 81.
  httpd_config_t scfg = HTTPD_DEFAULT_CONFIG();
  scfg.server_port = 81;
  scfg.ctrl_port = cfg.ctrl_port + 1;
  httpd_handle_t stream = nullptr;
  if (httpd_start(&stream, &scfg) == ESP_OK) {
    static const httpd_uri_t uStream = { .uri = "/stream", .method = HTTP_GET, .handler = streamHandler, .user_ctx = nullptr };
    httpd_register_uri_handler(stream, &uStream);
  }
  Serial.printf("[web] port 80 %s, stream port 81 %s\n", main ? "ok" : "FAILED", stream ? "ok" : "FAILED");
}
