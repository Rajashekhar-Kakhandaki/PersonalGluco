import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/glucose_provider.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GlucoseProvider>();
    final tir = provider.timeInRangePercentage;
    final tbr = provider.timeBelowRangePercentage;
    final tar = provider.timeAboveRangePercentage;
    final meanG = provider.meanGlucose;
    final eA1c = meanG > 0 ? (meanG + 46.7) / 28.7 : 0.0;
    final hasReadings = provider.readings.isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: Text(provider.isDemoMode ? "Benchmark Metrics & History" : "Health Metrics & History"),
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Time in Range Summary Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "TIME IN RANGE (TIR)",
                    style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  // Progress Bar for TIR
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      height: 18,
                      child: hasReadings
                          ? Row(
                              children: [
                                if (tbr > 0)
                                  Expanded(
                                    flex: tbr.toInt().clamp(1, 100),
                                    child: Container(color: const Color(0xFFE53935)),
                                  ),
                                if (tir > 0)
                                  Expanded(
                                    flex: tir.toInt().clamp(1, 100),
                                    child: Container(color: const Color(0xFF00C853)),
                                  ),
                                if (tar > 0)
                                  Expanded(
                                    flex: tar.toInt().clamp(1, 100),
                                    child: Container(color: const Color(0xFFFF9100)),
                                  ),
                              ],
                            )
                          : Container(
                              color: Colors.white12,
                              alignment: Alignment.center,
                              child: const Text("Awaiting Live Readings", style: TextStyle(color: Colors.white38, fontSize: 10)),
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _metricLegend("Hypo (<70)", hasReadings ? "${tbr.toStringAsFixed(1)}%" : "--", const Color(0xFFE53935)),
                      _metricLegend("Target (70-180)", hasReadings ? "${tir.toStringAsFixed(1)}%" : "--", const Color(0xFF00C853)),
                      _metricLegend("Hyper (>180)", hasReadings ? "${tar.toStringAsFixed(1)}%" : "--", const Color(0xFFFF9100)),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Stats Grid
            Row(
              children: [
                Expanded(
                  child: _statCard("Mean Glucose", hasReadings ? "${meanG.toStringAsFixed(0)} mg/dL" : "-- mg/dL", Icons.speed, Colors.cyanAccent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _statCard("Estimated A1C", hasReadings ? "${eA1c.toStringAsFixed(1)} %" : "-- %", Icons.bloodtype, Colors.purpleAccent),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Demo vs Personal stats
            if (provider.isDemoMode)
              Row(
                children: [
                  Expanded(
                    child: _statCard("Model MARD", "24.9 %", Icons.analytics, Colors.greenAccent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _statCard("Clinical Safety", "93.7% (A+B)", Icons.verified, Colors.amberAccent),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: _statCard("Readings Logged", "${provider.readings.length}", Icons.history, const Color(0xFF38BDF8)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _statCard("Target Range", "70 - 180 mg/dL", Icons.track_changes, const Color(0xFF00E676)),
                  ),
                ],
              ),

            const SizedBox(height: 20),

            // Recent Log Records
            const Text(
              "Recent Estimation Log",
              style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            if (!hasReadings)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  children: const [
                    Icon(Icons.timeline_outlined, size: 44, color: Colors.white24),
                    SizedBox(height: 12),
                    Text(
                      "No Personal Readings Recorded Yet",
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 6),
                    Text(
                      "Once your wristband streams or you log a calibration reading, your live personal glucose timeline will appear here.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.4),
                    ),
                  ],
                ),
              )
            else

            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: provider.readings.length.clamp(0, 10),
              itemBuilder: (context, index) {
                // Show latest first
                final r = provider.readings[provider.readings.length - 1 - index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                "${r.glucoseValue.toStringAsFixed(0)} mg/dL",
                                style: TextStyle(
                                  color: r.statusColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (r.isCalibrationPoint)
                                Container(
                                  margin: const EdgeInsets.only(left: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0284C7).withOpacity(0.3),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    "CALIBRATION",
                                    style: TextStyle(color: Color(0xFF38BDF8), fontSize: 9, fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            DateFormat('MMM d, hh:mm a').format(r.timestamp),
                            style: const TextStyle(color: Colors.white38, fontSize: 11),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            "${r.heartRate.toStringAsFixed(0)} bpm | ${r.temperature.toStringAsFixed(1)} °C",
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "SQI: ${(r.sqiMotion * 100).toStringAsFixed(0)}%",
                            style: TextStyle(color: r.sqiColor, fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricLegend(String label, String value, Color color) {
    return Column(
      children: [
        Row(
          children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
          ],
        ),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _statCard(String title, String val, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: Colors.white54, fontSize: 11)),
              const SizedBox(height: 2),
              Text(val, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }
}
