# PersonalGluco-AI: Flutter Mobile Application

A cross-platform mobile application for **Personalized Non-Invasive Continuous Glucose Estimation**.
This app connects to wearable hardware (PPG, Skin Temp, Accelerometer), performs on-device real-time AI inference, supports single-point daily calibration, and visualizes continuous glucose trends.

---

## 📱 Architecture & Features

### 1. On-Device AI Inference Engine (`lib/services/ai_inference_engine.dart`)
* **100% Offline & Microsecond Latency:** Runs the trained **ElasticNet** model directly in native Dart code without requiring an internet connection or cloud server.
* Uses the exact 21 features, normalization parameters, and model coefficients trained on the PhysioCGM clinical dataset (`c1s01`).
* Baseline intercept: `115.98 mg/dL`.

### 2. Daily Personal Calibration (`lib/screens/calibration_screen.dart`)
* Allows the user to input a single reference finger-prick blood glucose measurement (e.g. morning fasting reading).
* Calculates the individual physiological offset ($\Delta G$) to calibrate the optical sensor to the user's specific skin properties.

### 3. Live CGM Dashboard (`lib/screens/dashboard_screen.dart`)
* **Real-time Glucose Display:** Large color-coded glucose value (Crimson for Hypo $<70$, Emerald for Target Range $70-180$, Amber for Hyper $>180$).
* **Continuous Trend Chart:** Interactive 24-hour line graph using `fl_chart`.
* **Multimodal Telemetry:** Live Heart Rate (bpm), Skin Temperature (°C), and **Signal Quality Index (SQI)** motion gauge.
* **Instant Alarms:** Audio/visual warning banners when glucose enters critical zones.

### 4. Clinical Analytics (`lib/screens/analytics_screen.dart`)
* **Time in Range (TIR):** Standard clinical diabetes bar (% in target range, % below, % above).
* Mean glucose and Estimated A1c ($eA1c$).
* MARD benchmarking indicator ($20.1\%$) and Clarke Error Grid safety rating ($95.1\% \text{ Zone A+B}$).

### 5. Wearable Hardware Link (`lib/screens/device_screen.dart`)
* Bluetooth Low Energy (BLE) scanning and pairing for ESP32 / nRF52840 wearables.
* Built-in **Demo Simulator Toggle** so you can test all features and charts immediately without needing physical hardware!

---

## 🚀 How to Run the Flutter App

### Prerequisites
1. **Download Flutter SDK:**
   * Download the official Flutter Windows bundle from: [flutter.dev](https://docs.flutter.dev/get-started/install/windows)
   * Extract it to `C:\src\flutter` (or `C:\flutter`).
   * Add `C:\src\flutter\bin` to your Windows Environment Variables `PATH`.
2. **Verify installation:**
   ```bash
   flutter doctor
   ```

### Running on Physical Android Phone or Emulator
1. Connect your phone via USB with **USB Debugging** enabled in Developer Options (or launch an Android emulator).
2. Open terminal in `PhysioCGM/mobile_app`:
   ```bash
   cd D:\Projects\PersonalGluco\PhysioCGM\mobile_app
   ```
3. Get packages:
   ```bash
   flutter pub get
   ```
4. Launch the app:
   ```bash
   flutter run
   ```
