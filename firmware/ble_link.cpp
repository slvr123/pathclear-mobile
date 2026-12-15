// BLE link to the phone: distance up, phrase IDs and alert threshold down.
#include "config.h"
#include "modules.h"
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>

static BLECharacteristic *chTof = nullptr, *chPhrase = nullptr, *chThreshold = nullptr, *chStatus = nullptr;
static volatile bool connected = false;
static volatile uint32_t lastHeartbeat = 0;
static volatile bool thresholdPending = false;
static volatile uint16_t pendingThreshold = 0;
static volatile bool hotspotPending = false;
static String pendingSsid, pendingPassword;

class ServerCb : public BLEServerCallbacks {
  void onConnect(BLEServer *) override { connected = true; lastHeartbeat = millis(); Serial.println("[ble] phone connected"); }
  void onDisconnect(BLEServer *) override {
    connected = false;
    Serial.println("[ble] phone disconnected, advertising again");
    BLEDevice::startAdvertising();
  }
};

class PhraseCb : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *c) override {
    if (c->getLength() < 1) return;
    uint8_t id = c->getData()[0];
    lastHeartbeat = millis();
    if (id != PHRASE_HEARTBEAT) audioPlay(id);
  }
};

class ThresholdCb : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *c) override {
    if (c->getLength() < 2) return;
    uint8_t *d = c->getData();
    pendingThreshold = d[0] | (d[1] << 8);
    thresholdPending = true;
  }
};

// Payload "ssid\npassword". Rejected unless the SSID is 1..32 bytes without ';' and the password <= 64.
class HotspotCb : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *c) override {
    String v = c->getValue();
    int nl = v.indexOf('\n');
    if (nl < 1 || nl > 32 || v.length() - nl - 1 > 64 || v.substring(0, nl).indexOf(';') >= 0) {
      Serial.println("[ble] hotspot write rejected");
      return;
    }
    if (hotspotPending) return;   // loop has not taken the previous one yet
    pendingSsid = v.substring(0, nl);
    pendingPassword = v.substring(nl + 1);
    hotspotPending = true;
  }
};

void bleBegin(uint16_t thresholdMm) {
  BLEDevice::init(BLE_DEVICE_NAME);
  BLEDevice::setMTU(BLE_MTU);   // the status text is longer than the default 20-byte notification
  BLEServer *server = BLEDevice::createServer();
  server->setCallbacks(new ServerCb());
  BLEService *svc = server->createService(BLEUUID(UUID_SERVICE), 20);

  chTof = svc->createCharacteristic(UUID_CHAR_TOF, BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_NOTIFY);
  chTof->addDescriptor(new BLE2902());
  uint16_t inv = TOF_INVALID_MM;
  chTof->setValue((uint8_t *)&inv, 2);

  chPhrase = svc->createCharacteristic(UUID_CHAR_PHRASE, BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  chPhrase->setCallbacks(new PhraseCb());

  chThreshold = svc->createCharacteristic(UUID_CHAR_THRESHOLD, BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_WRITE);
  chThreshold->setCallbacks(new ThresholdCb());
  chThreshold->setValue((uint8_t *)&thresholdMm, 2);

  chStatus = svc->createCharacteristic(UUID_CHAR_STATUS, BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_NOTIFY);
  chStatus->addDescriptor(new BLE2902());
  chStatus->setValue("mode=standalone");

  BLECharacteristic *chHotspot = svc->createCharacteristic(UUID_CHAR_HOTSPOT, BLECharacteristic::PROPERTY_WRITE);
  chHotspot->setCallbacks(new HotspotCb());

  svc->start();
  BLEAdvertising *adv = BLEDevice::getAdvertising();
  adv->addServiceUUID(UUID_SERVICE);
  adv->setScanResponse(true);
  BLEDevice::startAdvertising();
  Serial.printf("[ble] advertising as \"%s\", address %s\n", BLE_DEVICE_NAME, BLEDevice::getAddress().toString().c_str());
}

bool bleConnected() { return connected; }
uint32_t bleLastHeartbeatMs() { return lastHeartbeat; }

void bleNotifyTof(uint16_t mm) {
  if (!chTof) return;
  chTof->setValue((uint8_t *)&mm, 2);
  if (connected) chTof->notify();
}

void bleSetStatus(const String &s) {
  if (!chStatus) return;
  chStatus->setValue(s.c_str());
  if (connected) chStatus->notify();
}

bool bleTakeHotspot(String &ssid, String &password) {
  if (!hotspotPending) return false;
  ssid = pendingSsid;
  password = pendingPassword;
  hotspotPending = false;
  return true;
}

bool bleTakeNewThreshold(uint16_t &mm) {
  if (!thresholdPending) return false;
  thresholdPending = false;
  mm = constrain(pendingThreshold, THRESHOLD_MIN_MM, THRESHOLD_MAX_MM);
  chThreshold->setValue((uint8_t *)&mm, 2);
  return true;
}
