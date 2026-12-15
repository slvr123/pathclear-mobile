// VL53L1X time-of-flight distance sensor (Pololu "VL53L1X" library).
#include "config.h"
#include "modules.h"
#include <Wire.h>
#include <VL53L1X.h>

static VL53L1X sensor;
static bool ok = false;

bool tofBegin() {
  static bool wireStarted = false;
  if (!wireStarted) {
    Wire.begin(PIN_I2C_SDA, PIN_I2C_SCL);
    Wire.setClock(400000);
    wireStarted = true;
  }
  sensor.setBus(&Wire);
  sensor.setTimeout(200);
  ok = sensor.init();
  if (!ok) {
    Serial.println("[tof] VL53L1X not found - check wiring (SDA D4, SCL D5, VIN 3V3, GND)");
    return false;
  }
  sensor.setDistanceMode(VL53L1X::Long);
  sensor.setMeasurementTimingBudget(TOF_TIMING_BUDGET_US);
  sensor.startContinuous(TOF_PERIOD_MS);
  Serial.printf("[tof] ok: VL53L1X long range, every %u ms\n", TOF_PERIOD_MS);
  return true;
}

bool tofOk() { return ok; }

bool tofPoll(uint16_t &mm, bool &valid) {
  if (!ok || !sensor.dataReady()) return false;
  sensor.read(false);
  if (sensor.timeoutOccurred()) { ok = false; Serial.println("[tof] read timeout - sensor lost, retrying every 5 s"); return false; }
  valid = (sensor.ranging_data.range_status == VL53L1X::RangeValid);
  mm = valid ? sensor.ranging_data.range_mm : TOF_INVALID_MM;
  return true;
}
