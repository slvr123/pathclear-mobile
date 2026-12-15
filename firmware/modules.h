// Function declarations shared between the firmware files.
#pragma once
#include <Arduino.h>

// audio.cpp
bool audioBegin();
void audioPlay(uint8_t phraseId);   // queue a clip; returns immediately
void audioFlush();                  // stop the current clip and drop queued clips
bool audioBusy();

// tof.cpp
bool tofBegin();
bool tofOk();
bool tofPoll(uint16_t &mm, bool &valid);  // true when a new reading arrived

// ble_link.cpp
void bleBegin(uint16_t thresholdMm);
bool bleConnected();
void bleNotifyTof(uint16_t mm);
void bleSetStatus(const String &s);
uint32_t bleLastHeartbeatMs();
bool bleTakeNewThreshold(uint16_t &mm);   // true once after the phone wrote a new threshold
bool bleTakeHotspot(String &ssid, String &password);  // true once after the phone wrote hotspot details

// net_cam.cpp
bool cameraBegin();
bool cameraReady();
void wifiBegin();
bool wifiLinkUp();
String wifiIp();
String wifiSsid();
void wifiSetCredentials(const String &ssid, const String &password);  // saves and reconnects
void webBegin();
