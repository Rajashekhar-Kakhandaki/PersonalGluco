class CalibrationProfile {
  final String participantId;
  final double referenceGlucose; // e.g. 110.0 mg/dL from morning finger-prick
  final double offset;           // Calibration delta to align individual baseline
  final DateTime calibratedAt;
  final bool isActive;

  CalibrationProfile({
    required this.participantId,
    required this.referenceGlucose,
    required this.offset,
    required this.calibratedAt,
    this.isActive = true,
  });

  Map<String, dynamic> toJson() => {
    'participantId': participantId,
    'referenceGlucose': referenceGlucose,
    'offset': offset,
    'calibratedAt': calibratedAt.toIso8601String(),
    'isActive': isActive,
  };

  factory CalibrationProfile.fromJson(Map<String, dynamic> json) => CalibrationProfile(
    participantId: json['participantId'] ?? 'c1s01',
    referenceGlucose: (json['referenceGlucose'] as num).toDouble(),
    offset: (json['offset'] as num).toDouble(),
    calibratedAt: DateTime.parse(json['calibratedAt']),
    isActive: json['isActive'] ?? true,
  );
}
