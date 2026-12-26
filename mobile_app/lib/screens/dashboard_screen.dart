import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../services/glucose_provider.dart';
import '../models/glucose_reading.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GlucoseProvider>();
    final reading = provider.latestReading;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // Modern Deep Slate
      appBar: AppBar(
        title: const Text(
          "PersonalGluco-AI",
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5),
        ),
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        actions: [
          // Simulator toggle visible ONLY in Demo Mode
          if (provider.isDemoMode)
            TextButton.icon(
              onPressed: () => provider.toggleSimulator(),
              icon: Icon(
                provider.isSimulatorActive ? Icons.pause_circle_filled : Icons.play_circle_fill,
                color: provider.isSimulatorActive ? const Color(0xFF00E676) : Colors.white70,
              ),
              label: Text(
                provider.isSimulatorActive ? "SIMULATING" : "START SIM",
                style: TextStyle(
                  color: provider.isSimulatorActive ? const Color(0xFF00E676) : Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          else
            // In Personal User Mode: Sleek Live Wearable Ready badge
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF00E676).withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF00E676).withOpacity(0.4), width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.circle, color: Color(0xFF00E676), size: 7),
                  SizedBox(width: 5),
                  Text(
                    "WEARABLE READY",
                    style: TextStyle(
                      color: Color(0xFF00E676),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
          IconButton(
            icon: const Icon(Icons.account_circle, color: Color(0xFF38BDF8), size: 26),
            tooltip: "My Health Profile",
            onPressed: () => _showProfileSheet(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: reading == null
          ? _buildEmptyPersonalState(context, provider)
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Hypo/Hyper Alert Banner
                  if (reading.status != GlucoseStatus.normal)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: reading.statusColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: reading.statusColor, width: 1.5),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, color: reading.statusColor, size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              reading.status == GlucoseStatus.hypoglycemia
                                  ? "Hypoglycemia Alert: Blood glucose below 70 mg/dL!"
                                  : "Hyperglycemia Alert: Blood glucose above 180 mg/dL!",
                              style: TextStyle(
                                color: reading.statusColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // 2. Primary Glucose Display Card
                  _buildMainGlucoseCard(context, reading, provider),

                  const SizedBox(height: 16),

                  // 3. Multimodal Telemetry Pills (HR, Temp, SQI)
                  _buildTelemetryRow(reading),

                  const SizedBox(height: 20),

                  // 4. Live Glucose Trend Chart
                  _buildChartCard(context, provider),

                  const SizedBox(height: 16),

                  // 5. Calibration Quick Status
                  _buildCalibrationStatusCard(context, provider),
                ],
              ),
            ),
    );
  }

  Widget _buildMainGlucoseCard(BuildContext context, GlucoseReading reading, GlucoseProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: reading.statusColor.withOpacity(0.5), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: reading.statusColor.withOpacity(0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          )
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "NON-INVASIVE ESTIMATION",
                style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: reading.statusColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  reading.statusText,
                  style: TextStyle(color: reading.statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                reading.glucoseValue.toStringAsFixed(0),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 72,
                  fontWeight: FontWeight.w900,
                  shadows: [
                    Shadow(color: reading.statusColor.withOpacity(0.5), blurRadius: 18)
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                "mg/dL",
                style: TextStyle(color: Colors.white70, fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            "Last measured: ${DateFormat('hh:mm:ss a').format(reading.timestamp)}",
            style: const TextStyle(color: Colors.white38, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryRow(GlucoseReading reading) {
    return Row(
      children: [
        Expanded(
          child: _telemetryPill(
            icon: Icons.favorite,
            iconColor: Colors.pinkAccent,
            label: "Pulse / HR",
            value: "${reading.heartRate.toStringAsFixed(0)} bpm",
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _telemetryPill(
            icon: Icons.thermostat,
            iconColor: Colors.amber,
            label: "Skin Temp",
            value: "${reading.temperature.toStringAsFixed(1)} °C",
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _telemetryPill(
            icon: Icons.shield,
            iconColor: reading.sqiColor,
            label: "Motion SQI",
            value: "${(reading.sqiMotion * 100).toStringAsFixed(0)}%",
          ),
        ),
      ],
    );
  }

  Widget _telemetryPill({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildChartCard(BuildContext context, GlucoseProvider provider) {
    final readings = provider.readings;
    if (readings.isEmpty) return const SizedBox.shrink();

    // Prepare chart spots
    final spots = <FlSpot>[];
    for (int i = 0; i < readings.length; i++) {
      spots.add(FlSpot(i.toDouble(), readings[i].glucoseValue));
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text(
                "GLUCOSE CONTINUOUS TREND",
                style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
              ),
              Text(
                "Target: 70 - 180 mg/dL",
                style: TextStyle(color: Color(0xFF00E676), fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 180,
            child: LineChart(
              LineChartData(
                minY: 40,
                maxY: 240,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) {
                    if (value == 70 || value == 180) {
                      return FlLine(color: const Color(0xFF00E676).withOpacity(0.4), strokeWidth: 1.5, dashArray: [6, 4]);
                    }
                    return FlLine(color: Colors.white10, strokeWidth: 0.8);
                  },
                ),
                titlesData: FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    curveSmoothness: 0.25,
                    color: const Color(0xFF38BDF8), // Cyan/Sky Blue
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: const Color(0xFF38BDF8).withOpacity(0.1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalibrationStatusCard(BuildContext context, GlucoseProvider provider) {
    final cal = provider.calibration;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          const Icon(Icons.tune, color: Color(0xFF38BDF8), size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Personalized Calibration Profile",
                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
                Text(
                  cal != null
                      ? "Calibrated to ${cal.referenceGlucose.toStringAsFixed(0)} mg/dL (Offset: ${cal.offset >= 0 ? '+' : ''}${cal.offset.toStringAsFixed(1)})"
                      : (provider.isDemoMode
                          ? "Using PhysioCGM Benchmark Baseline Profile"
                          : "Personal Adaptive Baseline Active"),
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showProfileSheet(BuildContext context) async {
    final profile = await AuthService.getUserProfile();
    final isDemo = profile['isDemo'] == true;

    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.person, color: Color(0xFF38BDF8), size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile['name'] ?? "My Health Profile",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          profile['email'] ?? "user@personalg.ai",
                          style: const TextStyle(color: Colors.white60, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00E676).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF00E676), width: 1),
                    ),
                    child: const Text(
                      "ONLINE",
                      style: TextStyle(
                        color: Color(0xFF00E676),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(color: Colors.white10),
              const SizedBox(height: 12),

              if (isDemo) ...[
                _buildProfileRow("Mode", "Demo / Evaluation Review", Icons.science_outlined),
                const SizedBox(height: 10),
                _buildProfileRow("AI Model", "Multi-Subject (30,540 samples)", Icons.memory),
                const SizedBox(height: 10),
                _buildProfileRow("Clinical Safety", "93.73% Clarke Zone A+B", Icons.verified_user_outlined),
                const SizedBox(height: 10),
                _buildProfileRow("Target Range", profile['targetRange'] ?? "70 - 180 mg/dL", Icons.track_changes),
              ] else ...[
                _buildProfileRow("Mode", "Personal Continuous Monitor", Icons.person_pin_outlined),
                const SizedBox(height: 10),
                _buildProfileRow("Target Range", profile['targetRange'] ?? "70 - 180 mg/dL", Icons.track_changes),
                const SizedBox(height: 10),
                _buildProfileRow("Wearable Link", "Continuous Bluetooth LE", Icons.bluetooth_connected),
                const SizedBox(height: 10),
                _buildProfileRow("Data Privacy", "100% On-Device Offline Storage", Icons.shield_outlined),
              ],
              const SizedBox(height: 10),
              _buildProfileRow("Session State", "Persistent (Offline Cached)", Icons.lock_clock),

              const SizedBox(height: 24),
              SizedBox(
                height: 46,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await AuthService.logout();
                    if (!context.mounted) return;
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false,
                    );
                  },
                  icon: const Icon(Icons.logout, color: Colors.redAccent, size: 20),
                  label: const Text(
                    "Sign Out of This Device",
                    style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.redAccent, width: 1.2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProfileRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF38BDF8)),
        const SizedBox(width: 10),
        Text(
          "$label:",
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildEmptyPersonalState(BuildContext context, GlucoseProvider provider) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          Center(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withOpacity(0.12),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.3), width: 1.5),
              ),
              child: const Icon(Icons.monitor_heart, size: 56, color: Color(0xFF38BDF8)),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            "Personal Monitor Ready",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            "You are logged into your private health profile. Start by entering your baseline finger-prick calibration or connecting your wearable wristband.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 28),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.tune, color: Color(0xFF38BDF8), size: 20),
                    SizedBox(width: 8),
                    Text(
                      "Step 1: Complete Calibration",
                      style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  "Take a standard morning finger-prick and enter it in the Calibration tab to calibrate the AI model to your unique baseline vascular elasticity.",
                  style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
                ),
                const SizedBox(height: 16),
                Row(
                  children: const [
                    Icon(Icons.bluetooth, color: Color(0xFF00E676), size: 20),
                    SizedBox(width: 8),
                    Text(
                      "Step 2: Connect Wearable Wristband",
                      style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  "Power on your ESP32 wristband and link it under the Wearable tab to begin continuous non-invasive optical data streaming.",
                  style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          Center(
            child: TextButton.icon(
              onPressed: () {
                provider.setDemoMode(true);
              },
              icon: const Icon(Icons.science_outlined, color: Colors.white38, size: 16),
              label: const Text(
                "Load Demo Benchmark Data (For College Review)",
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
