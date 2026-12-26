/*
 * PersonalGluco-AI: Wearable Sensor Node Firmware (ESP32)
 * Reads MAX30102 (PPG), TMP117 / MLX90614 (Skin Temp), and MPU6050 (Motion)
 * Advertises via Bluetooth Low Energy (BLE) to the PersonalGluco Flutter App.
 */

#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <Wire.h>

#define SERVICE_UUID        "4fafc201-1fb5-459e-8fcc-c5c9c331914b"
#define CHARACTERISTIC_UUID "beb5483e-36e1-4688-b7f5-ea07361b26a8"

BLEServer* pServer = NULL;
BLECharacteristic* pCharacteristic = NULL;
bool deviceConnected = false;

class MyServerCallbacks: public BLEServerCallbacks {
    void onConnect(BLEServer* pServer) {
      deviceConnected = true;
      Serial.println("[BLE] PersonalGluco App Connected!");
    };

    void onDisconnect(BLEServer* pServer) {
      deviceConnected = false;
      Serial.println("[BLE] PersonalGluco App Disconnected.");
      pServer->getAdvertising()->start();
    }
};

void setup() {
  Serial.begin(115200);
  Wire.begin();

  Serial.println("[SYSTEM] Initializing PersonalGluco-AI Wearable...");

  // Initialize BLE
  BLEDevice::init("PersonalGluco-ESP32");
  pServer = BLEDevice::createServer();
  pServer->setCallbacks(new MyServerCallbacks());

  BLEService *pService = pServer->createService(SERVICE_UUID);
  pCharacteristic = pService->createCharacteristic(
                      CHARACTERISTIC_UUID,
                      BLECharacteristic::PROPERTY_READ   |
                      BLECharacteristic::PROPERTY_NOTIFY
                    );
  pCharacteristic->addDescriptor(new BLE2902());
  pService->start();

  BLEAdvertising *pAdvertising = BLEDevice::getAdvertising();
  pAdvertising->addServiceUUID(SERVICE_UUID);
  pAdvertising->setScanResponse(true);
  pAdvertising->setMinPreferred(0x06);
  pAdvertising->setMinPreferred(0x12);
  BLEDevice::startAdvertising();

  Serial.println("[BLE] Advertising ready as 'PersonalGluco-ESP32'!");
}

void loop() {
  if (deviceConnected) {
    // 1. In real deployment: read sensors MAX30102, TMP117, MPU6050
    // Example telemetry payload: HR, Temp, SQI
    float hr = 72.5;     // bpm from MAX30102 pulse peak
    float temp = 33.6;   // °C from skin temperature sensor
    float sqi = 0.88;    // Motion SQI from MPU6050 accelerometer

    // Format packet: "HR,TEMP,SQI"
    char packet[64];
    snprintf(packet, sizeof(packet), "%.1f,%.2f,%.2f", hr, temp, sqi);

    pCharacteristic->setValue((uint8_t*)packet, strlen(packet));
    pCharacteristic->notify();

    Serial.print("[TX] Sent packet to phone: ");
    Serial.println(packet);
  }

  delay(4000); // Send update every 4 seconds
}
