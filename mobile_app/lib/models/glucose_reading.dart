import 'package:flutter/material.dart';

enum GlucoseStatus {
  hypoglycemia, // < 70 mg/dL
  normal,       // 70 - 180 mg/dL
  hyperglycemia // > 180 mg/dL
}

class GlucoseReading {
  final DateTime timestamp;
  final double glucoseValue; // mg/dL
  final double heartRate;    // bpm
  final double temperature;  // °C
  final double sqiMotion;    // 0.0 to 1.0 (Signal Quality Index)
  final bool isCalibrationPoint;

  GlucoseReading({
    required this.timestamp,
    required this.glucoseValue,
    required this.heartRate,
    required this.temperature,
    required this.sqiMotion,
    this.isCalibrationPoint = false,
  });

  GlucoseStatus get status {
    if (glucoseValue < 70.0) return GlucoseStatus.hypoglycemia;
    if (glucoseValue > 180.0) return GlucoseStatus.hyperglycemia;
    return GlucoseStatus.normal;
  }

  Color get statusColor {
    switch (status) {
      case GlucoseStatus.hypoglycemia:
        return const Color(0xFFE53935); // Crimson Red
      case GlucoseStatus.normal:
        return const Color(0xFF00C853); // Medical Green
      case GlucoseStatus.hyperglycemia:
        return const Color(0xFFFF9100); // Warning Amber
    }
  }

  String get statusText {
    switch (status) {
      case GlucoseStatus.hypoglycemia:
        return "LOW (Hypoglycemia)";
      case GlucoseStatus.normal:
        return "IN TARGET RANGE";
      case GlucoseStatus.hyperglycemia:
        return "HIGH (Hyperglycemia)";
    }
  }

  String get sqiText {
    if (sqiMotion >= 0.5) return "Excellent (Resting)";
    if (sqiMotion >= 0.2) return "Moderate (Minor Motion)";
    return "Poor (Motion Detected)";
  }

  Color get sqiColor {
    if (sqiMotion >= 0.5) return const Color(0xFF00C853);
    if (sqiMotion >= 0.2) return const Color(0xFFFFB300);
    return const Color(0xFFE53935);
  }
}
