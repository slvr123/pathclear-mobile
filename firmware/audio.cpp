// Plays pre-recorded WAV clips from flash (LittleFS) through the MAX98357A over I2S.
// Clip format: WAV, 16-bit PCM, mono (stereo is mixed down), 16000 Hz recommended.
#include "config.h"
#include "modules.h"
#include "clips.h"
#include <LittleFS.h>
#include "ESP_I2S.h"

static I2SClass i2s;
static QueueHandle_t audioQueue = nullptr;
static volatile bool stopRequested = false;
static volatile bool playing = false;
static uint32_t currentRate = AUDIO_DEFAULT_RATE;

static inline uint32_t rd32(const uint8_t *p) { return p[0] | (p[1] << 8) | (p[2] << 16) | ((uint32_t)p[3] << 24); }
static inline uint16_t rd16(const uint8_t *p) { return p[0] | (p[1] << 8); }

static void setRate(uint32_t rate) {
  if (rate == currentRate) return;
  if (i2s.configureTX(rate, I2S_DATA_BIT_WIDTH_16BIT, I2S_SLOT_MODE_MONO, I2S_STD_SLOT_BOTH)) currentRate = rate;
}

static void writeSilence(uint32_t ms) {
  static int16_t zeros[256] = {0};
  uint32_t samples = currentRate * ms / 1000;
  while (samples > 0) {
    uint32_t n = samples > 256 ? 256 : samples;
    i2s.write((const uint8_t *)zeros, n * 2);
    samples -= n;
  }
}

// Used when a clip file is missing, so the prototype still makes a sound.
static void beep(uint8_t count) {
  setRate(AUDIO_DEFAULT_RATE);
  static int16_t buf[256];
  for (uint8_t b = 0; b < count && !stopRequested; b++) {
    uint32_t total = currentRate * 120 / 1000, done = 0;
    while (done < total) {
      uint32_t n = min((uint32_t)256, total - done);
      for (uint32_t i = 0; i < n; i++) {
        float t = (float)(done + i) / currentRate;
        buf[i] = (int16_t)(sinf(2 * PI * 880 * t) * 12000 * AUDIO_VOLUME_PERCENT / 100);
      }
      i2s.write((const uint8_t *)buf, n * 2);
      done += n;
    }
    writeSilence(100);
  }
}

static bool playWav(const char *path) {
  File f = LittleFS.open(path, "r");
  if (!f) return false;
  uint8_t h[12];
  if (f.read(h, 12) != 12 || memcmp(h, "RIFF", 4) != 0 || memcmp(h + 8, "WAVE", 4) != 0) { f.close(); return false; }

  uint16_t format = 0, channels = 0, bits = 0;
  uint32_t rate = 0, dataLen = 0;
  bool haveFmt = false, haveData = false;
  while (f.available() >= 8) {
    uint8_t c[8];
    f.read(c, 8);
    uint32_t len = rd32(c + 4);
    if (memcmp(c, "fmt ", 4) == 0 && len >= 16) {
      uint8_t b[16];
      if (f.read(b, 16) != 16) break;
      format = rd16(b); channels = rd16(b + 2); rate = rd32(b + 4); bits = rd16(b + 14);
      f.seek(f.position() + (len - 16) + (len & 1));
      haveFmt = true;
    } else if (memcmp(c, "data", 4) == 0) {
      dataLen = len; haveData = true;
      break;
    } else {
      f.seek(f.position() + len + (len & 1));
    }
  }
  if (!haveFmt || !haveData || format != 1 || bits != 16 || channels < 1 || channels > 2 || rate < 8000 || rate > 48000) {
    Serial.printf("[audio] %s: unsupported WAV (need 16-bit PCM, mono or stereo)\n", path);
    f.close();
    return false;
  }

  setRate(rate);
  static int16_t in[512];
  uint32_t remaining = min(dataLen, (uint32_t)f.available());
  while (remaining > 0 && !stopRequested) {
    size_t want = min((uint32_t)sizeof(in), remaining);
    want -= want % (2 * channels);
    if (want == 0) break;
    size_t got = f.read((uint8_t *)in, want);
    if (got == 0) break;
    remaining -= got;
    size_t frames = got / (2 * channels);
    for (size_t i = 0; i < frames; i++) {
      int32_t s = (channels == 2) ? ((int32_t)in[2 * i] + in[2 * i + 1]) / 2 : in[i];
      in[i] = (int16_t)(s * AUDIO_VOLUME_PERCENT / 100);
    }
    i2s.write((const uint8_t *)in, frames * 2);
  }
  f.close();
  return true;
}

static void audioTask(void *) {
  uint8_t id;
  for (;;) {
    if (xQueueReceive(audioQueue, &id, portMAX_DELAY) != pdTRUE) continue;
    stopRequested = false;
    playing = true;
    char path[24];
    snprintf(path, sizeof(path), "/clips/%03u.wav", id);
    Serial.printf("[amp] playing phrase %u\n", id);
    if (!playWav(path)) {
      Serial.printf("[audio] no usable clip for phrase %u, beeping instead\n", id);
      beep(id <= 4 ? id : 2);
    }
    writeSilence(120);
    playing = false;
  }
}

bool audioBegin() {
  if (!LittleFS.begin(true)) Serial.println("[audio] LittleFS mount failed");
  LittleFS.mkdir("/clips");
  // Install the built-in clips that are not in flash yet; clips uploaded over Wi-Fi are kept.
  for (const EmbeddedClip &c : EMBEDDED_CLIPS) {
    char path[24];
    snprintf(path, sizeof(path), "/clips/%03u.wav", c.id);
    if (LittleFS.exists(path)) continue;
    File f = LittleFS.open(path, "w");
    if (!f || f.write(c.data, c.len) != c.len) { Serial.printf("[audio] could not install %s\n", path); if (f) { f.close(); LittleFS.remove(path); } continue; }
    f.close();
  }
  i2s.setPins(PIN_I2S_BCLK, PIN_I2S_LRC, PIN_I2S_DIN);
  if (!i2s.begin(I2S_MODE_STD, AUDIO_DEFAULT_RATE, I2S_DATA_BIT_WIDTH_16BIT, I2S_SLOT_MODE_MONO, I2S_STD_SLOT_BOTH)) {
    Serial.println("[audio] I2S start failed");
    return false;
  }
  audioQueue = xQueueCreate(8, sizeof(uint8_t));
  xTaskCreatePinnedToCore(audioTask, "audio", 4096, nullptr, 3, nullptr, 1);
  int clips = 0;
  File dir = LittleFS.open("/clips");
  for (File f = dir.openNextFile(); f; f = dir.openNextFile()) clips++;
  Serial.printf("[amp] I2S ok (BCLK %d, LRC %d, DIN %d), %d clips in flash, volume %d%%\n", PIN_I2S_BCLK, PIN_I2S_LRC, PIN_I2S_DIN, clips,
                AUDIO_VOLUME_PERCENT);
  return true;
}

void audioPlay(uint8_t phraseId) {
  if (phraseId == PHRASE_HEARTBEAT || !audioQueue) return;
  xQueueSend(audioQueue, &phraseId, 0);
}

void audioFlush() {
  if (!audioQueue) return;
  xQueueReset(audioQueue);
  stopRequested = true;
}

bool audioBusy() { return playing || (audioQueue && uxQueueMessagesWaiting(audioQueue) > 0); }
