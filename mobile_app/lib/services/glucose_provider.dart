import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/glucose_reading.dart';
import '../models/calibration_profile.dart';
import 'ai_inference_engine.dart';

class GlucoseProvider extends ChangeNotifier {
  final List<GlucoseReading> _readings = [];
  CalibrationProfile? _calibration;
  bool _isSimulatorActive = false;
  bool _isDemoMode = false;
  Timer? _simulatorTimer;
  final Random _rng = Random();

  List<GlucoseReading> get readings => List.unmodifiable(_readings);
  GlucoseReading? get latestReading => _readings.isNotEmpty ? _readings.last : null;
  CalibrationProfile? get calibration => _calibration;
  bool get isSimulatorActive => _isSimulatorActive;
  bool get isDemoMode => _isDemoMode;
  double get personalOffset => _calibration?.offset ?? 0.0;

  void setDemoMode(bool demo) {
    _isDemoMode = demo;
    if (_isDemoMode) {
      if (_readings.isEmpty) {
        _seedInitialHistory();
      }
    } else {
      // In personal user mode, clear any dummy simulator data
      _readings.clear();
      _isSimulatorActive = false;
      _simulatorTimer?.cancel();
    }
    notifyListeners();
  }

  // Time in Range (TIR) metrics
  double get timeInRangePercentage {
    if (_readings.isEmpty) return 0.0;
    int inRange = _readings.where((r) => r.status == GlucoseStatus.normal).length;
    return (inRange / _readings.length) * 100.0;
  }

  double get timeBelowRangePercentage {
    if (_readings.isEmpty) return 0.0;
    int below = _readings.where((r) => r.status == GlucoseStatus.hypoglycemia).length;
    return (below / _readings.length) * 100.0;
  }

  double get timeAboveRangePercentage {
    if (_readings.isEmpty) return 0.0;
    int above = _readings.where((r) => r.status == GlucoseStatus.hyperglycemia).length;
    return (above / _readings.length) * 100.0;
  }

  double get meanGlucose {
    if (_readings.isEmpty) return 0.0;
    double sum = _readings.fold(0.0, (acc, r) => acc + r.glucoseValue);
    return sum / _readings.length;
  }

  GlucoseProvider() {
    // Empty by default for personal users.
    // Demo data will only be populated when Demo Mode is explicitly enabled.
  }

  void _seedInitialHistory() {
    final now = DateTime.now();
    double currentG = 118.0;

    for (int i = 30; i >= 1; i--) {
      final t = now.subtract(Duration(minutes: i * 5));
      // Subtle natural drift
      currentG += (_rng.nextDouble() - 0.48) * 3.5;
      currentG = max(65.0, min(210.0, currentG));

      _readings.add(GlucoseReading(
        timestamp: t,
        glucoseValue: double.parse(currentG.toStringAsFixed(1)),
        heartRate: 68.0 + _rng.nextDouble() * 15.0,
        temperature: 32.5 + _rng.nextDouble() * 0.8,
        sqiMotion: 0.65 + _rng.nextDouble() * 0.3,
      ));
    }
    notifyListeners();
  }

  /// Sets morning reference calibration finger-prick
  void setCalibration(double fingerPrickValue) {
    double uncalibratedPred = _readings.isNotEmpty
        ? (_readings.last.glucoseValue - personalOffset)
        : AIInferenceEngine.baseIntercept;

    double newOffset = fingerPrickValue - uncalibratedPred;

    _calibration = CalibrationProfile(
      participantId: _isDemoMode ? "demo_reviewer" : "personal_user",
      referenceGlucose: fingerPrickValue,
      offset: newOffset,
      calibratedAt: DateTime.now(),
    );

    // Add immediate calibrated reading
    _readings.add(GlucoseReading(
      timestamp: DateTime.now(),
      glucoseValue: fingerPrickValue,
      heartRate: _readings.isNotEmpty ? _readings.last.heartRate : 72.0,
      temperature: _readings.isNotEmpty ? _readings.last.temperature : 33.5,
      sqiMotion: 0.95,
      isCalibrationPoint: true,
    ));

    notifyListeners();
  }

  /// Ingests a new 21-element raw feature vector (from ESP32 BLE or Simulator)
  void processRawFeatures(List<double> rawFeatures) {
    double predictedGlucose = AIInferenceEngine.predictGlucose(
      rawFeatures,
      personalOffset: personalOffset,
    );

    // Extract quick display telemetry from feature vector
    double hr = rawFeatures[5];    // ppg_hr
    double temp = rawFeatures[11]; // temp_mean
    double sqi = rawFeatures[20];  // sqi_motion

    final newReading = GlucoseReading(
      timestamp: DateTime.now(),
      glucoseValue: double.parse(predictedGlucose.toStringAsFixed(1)),
      heartRate: double.parse(hr.toStringAsFixed(1)),
      temperature: double.parse(temp.toStringAsFixed(2)),
      sqiMotion: double.parse(sqi.toStringAsFixed(2)),
    );

    _readings.add(newReading);
    if (_readings.length > 200) {
      _readings.removeAt(0); // keep rolling buffer
    }

    notifyListeners();
  }

  /// Toggles built-in sensor simulator to test live tracking without hardware
  void toggleSimulator() {
    _isSimulatorActive = !_isSimulatorActive;
    if (_isSimulatorActive) {
      _startSimulator();
    } else {
      _simulatorTimer?.cancel();
    }
    notifyListeners();
  }

  void _startSimulator() {
    _simulatorTimer?.cancel();
    _simulatorTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      // Synthesize realistic 21 features with slight dynamic variations
      double hr = 72.0 + sin(DateTime.now().second * 0.1) * 8.0;
      double temp = 33.8 + (_rng.nextDouble() - 0.5) * 0.4;
      double sqi = 0.75 + (_rng.nextDouble() - 0.5) * 0.2;

      List<double> features = [
        0.001, 80.0, -0.3, 14.0, 9000.0, // PPG stats
        hr, 60000.0 / hr, 55.0, 42.0,     // HR, IBI, SDNN, RMSSD
        92.0, 84.0,                       // Pulse amplitude
        temp, 0.1, temp - 0.2, temp + 0.2, 0.4, 0.002, // Temp features
        64.0, 4.0, 110.0, sqi            // ACC & SQI
      ];

      processRawFeatures(features);
    });
  }

  @override
  void dispose() {
    _simulatorTimer?.cancel();
    super.dispose();
  }
}
