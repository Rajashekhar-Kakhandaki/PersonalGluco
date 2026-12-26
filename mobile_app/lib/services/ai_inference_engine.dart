import 'dart:math';

/// PersonalGluco-AI: On-Device Lightweight Inference Engine
/// Computes offline glucose estimations in microsecond time from wearable features.
class AIInferenceEngine {
  static const String modelName = "Multi-Subject ElasticNet (10 Participants / 30,540 samples)";
  static const double baseIntercept = 129.32039947609692;

  static const List<String> featureNames = [
    "ppg_mean", "ppg_std", "ppg_skew", "ppg_kurtosis", "ppg_energy",
    "ppg_hr", "ppg_ibi_mean", "ppg_sdnn", "ppg_rmssd", 
    "ppg_pulse_amp_mean", "ppg_pulse_amp_std",
    "temp_mean", "temp_std", "temp_min", "temp_max", "temp_range", "temp_slope",
    "acc_mean", "acc_std", "acc_max", "sqi_motion"
  ];

  static const List<double> scalerMean = [
    -0.0004534862318729397,
    83.72756451788703,
    -0.29323548283887774,
    13.086512982054078,
    9937.552157937384,
    75.29320116339383,
    817.1505662467946,
    187.2370635201186,
    239.084363966198,
    95.82769636149816,
    83.67673508083038,
    33.60722248271248,
    0.12105290595400994,
    33.35895776031435,
    33.82494957432875,
    0.46599181401440737,
    -0.000531141412319825,
    64.03904972925906,
    4.7176747731683175,
    127.53015916021435,
    0.5328276017133577
  ];

  static const List<double> scalerScale = [
    0.07668160825027051,
    54.10398522813043,
    0.6690464017030978,
    26.73403111777633,
    16025.85335459877,
    11.046952983386033,
    140.9072888315336,
    75.7713915138506,
    106.67443285875358,
    62.639193794370755,
    68.56913873041397,
    1.787655979419746,
    0.267958486315304,
    1.932363367368188,
    1.7016041029936917,
    0.7847472168998164,
    0.16348206392642156,
    2.5809230293083867,
    5.273124678511225,
    48.30160331800971,
    0.31436463837129414
  ];

  static const List<double> coefficients = [
    0.0,
    0.0,
    0.0,
    -0.1223655178962281,
    1.0301583339586398,
    1.8532156351642977,
    -2.1622214290369017,
    -1.5720689634761849,
    -0.9729984643402217,
    0.0,
    1.4786728022952063,
    -0.5515183370142965,
    0.0,
    -0.32160832609014844,
    -1.530036346980038,
    -1.2300399894642489,
    0.0,
    -0.2703324709550828,
    -0.9556797251551932,
    0.786161412323386,
    0.0
  ];

  /// Runs real-time inference on a 21-element raw feature vector.
  /// Applies standard scaling, linear model weights, and personal calibration offset.
  static double predictGlucose(List<double> rawFeatures, {double personalOffset = 0.0}) {
    if (rawFeatures.length != featureNames.length) {
      throw ArgumentError(
        "Expected ${featureNames.length} features, but received ${rawFeatures.length}",
      );
    }

    double estimatedGlucose = baseIntercept;

    for (int i = 0; i < featureNames.length; i++) {
      // Scale feature: (x - mean) / scale
      double normalized = (rawFeatures[i] - scalerMean[i]) / scalerScale[i];
      estimatedGlucose += normalized * coefficients[i];
    }

    // Apply personal calibration offset from morning finger-prick
    estimatedGlucose += personalOffset;

    // Physiological boundary clipping (40 mg/dL to 350 mg/dL)
    return max(40.0, min(350.0, estimatedGlucose));
  }
}
