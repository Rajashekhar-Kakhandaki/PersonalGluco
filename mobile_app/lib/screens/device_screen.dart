import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/glucose_provider.dart';

class DeviceScreen extends StatefulWidget {
  const DeviceScreen({Key? key}) : super(key: key);

  @override
  State<DeviceScreen> createState() => _DeviceScreenState();
}

class _DeviceScreenState extends State<DeviceScreen> {
  bool _isScanning = false;
  String? _connectedDevice;

  void _toggleScan() {
    setState(() => _isScanning = !_isScanning);

    if (_isScanning) {
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() {
            _isScanning = false;
            _connectedDevice = "PersonalGluco-ESP32 (BLE)";
          });
        }
      });
    }
  }

  void _disconnect() {
    setState(() {
      _connectedDevice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GlucoseProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: const Text("Wearable Hardware Link"),
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Connection Status Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _connectedDevice != null ? const Color(0xFF00C853) : Colors.white10,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: _connectedDevice != null
                          ? const Color(0xFF00C853).withOpacity(0.2)
                          : Colors.white10,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _connectedDevice != null ? Icons.bluetooth_connected : Icons.bluetooth,
                      color: _connectedDevice != null ? const Color(0xFF00E676) : Colors.white54,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _connectedDevice != null ? "DEVICE CONNECTED" : "NO HARDWARE CONNECTED",
                          style: TextStyle(
                            color: _connectedDevice != null ? const Color(0xFF00E676) : Colors.white54,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _connectedDevice ?? "Pair with ESP32 Wearable",
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        if (_connectedDevice != null)
                          const Text(
                            "Streaming PPG (64Hz) + Temp + ACC",
                            style: TextStyle(color: Colors.white38, fontSize: 11),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Scan / Connect Action
            if (_connectedDevice == null)
              ElevatedButton.icon(
                onPressed: _isScanning ? null : _toggleScan,
                icon: _isScanning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.search),
                label: Text(_isScanning ? "Scanning for BLE..." : "Scan for Wearable (BLE)"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: _disconnect,
                icon: const Icon(Icons.link_off, color: Colors.redAccent),
                label: const Text("Disconnect Wearable", style: TextStyle(color: Colors.redAccent)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.redAccent),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),

            const SizedBox(height: 24),

            // Hardware Specs Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    "Supported Hardware Sensors",
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  SizedBox(height: 10),
                  _SpecRow(title: "Optical PPG:", subtitle: "MAX30102 / MAX30105 (64 Hz)"),
                  _SpecRow(title: "Skin Temp:", subtitle: "TMP117 / MLX90614 (4 Hz)"),
                  _SpecRow(title: "Motion / IMU:", subtitle: "MPU6050 / LSM6DSOX (32 Hz)"),
                  _SpecRow(title: "Microcontroller:", subtitle: "ESP32-WROOM / ESP32-C3 / nRF52840"),
                ],
              ),
            ),

            const Spacer(),

            // Built-in Simulator Toggle
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        "Demo / Test Simulator",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      SizedBox(height: 2),
                      Text(
                        "Simulates live PhysioCGM streams",
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                  Switch(
                    value: provider.isSimulatorActive,
                    activeColor: const Color(0xFF00E676),
                    onChanged: (val) => provider.toggleSimulator(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  final String title;
  final String subtitle;
  const _SpecRow({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Row(
        children: [
          Text(title, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(width: 8),
          Text(subtitle, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
