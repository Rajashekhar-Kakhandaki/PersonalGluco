import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/glucose_provider.dart';

class CalibrationScreen extends StatefulWidget {
  const CalibrationScreen({Key? key}) : super(key: key);

  @override
  State<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends State<CalibrationScreen> {
  final TextEditingController _controller = TextEditingController();
  String _mealContext = "Fasting Morning";

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submitCalibration() {
    final text = _controller.text.trim();
    final value = double.tryParse(text);

    if (value == null || value < 40 || value > 400) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter a valid glucose value between 40 and 400 mg/dL."),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    context.read<GlucoseProvider>().setCalibration(value);
    _controller.clear();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Calibrated baseline successfully to $value mg/dL!"),
        backgroundColor: const Color(0xFF00C853),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GlucoseProvider>();
    final cal = provider.calibration;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: const Text("Personal Calibration"),
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Clinical Explanation Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    "Individual Physiological Profile",
                    style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 8),
                  Text(
                    "Optical PPG and skin properties differ for each individual. Entering 1 capillary finger-prick calibration reading per day locks in your personalized baseline. All subsequent continuous measurements are 100% non-invasive.",
                    style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Input Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Enter Reference Capillary Reading",
                    style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                          decoration: InputDecoration(
                            hintText: "e.g. 110",
                            hintStyle: const TextStyle(color: Colors.white30),
                            suffixText: "mg/dL",
                            suffixStyle: const TextStyle(color: Colors.white70, fontSize: 14),
                            filled: true,
                            fillColor: const Color(0xFF0F172A),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Measurement Context Selector
                  DropdownButtonFormField<String>(
                    value: _mealContext,
                    dropdownColor: const Color(0xFF1E293B),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFF0F172A),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: "Fasting Morning", child: Text("Fasting (Morning)")),
                      DropdownMenuItem(value: "2h Post-Meal", child: Text("2h Post-Prandial (After Meal)")),
                      DropdownMenuItem(value: "Pre-Bedtime", child: Text("Pre-Bedtime")),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _mealContext = val);
                    },
                  ),

                  const SizedBox(height: 20),

                  ElevatedButton(
                    onPressed: _submitCalibration,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Center(
                      child: Text(
                        "Lock Calibration Baseline",
                        style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Active Calibration Status
            if (cal != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF00C853).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF00C853).withOpacity(0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Active Calibration Status",
                      style: TextStyle(color: Color(0xFF00E676), fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Reference Value: ${cal.referenceGlucose.toStringAsFixed(0)} mg/dL",
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    Text(
                      "Personalized Delta Offset: ${cal.offset >= 0 ? '+' : ''}${cal.offset.toStringAsFixed(1)} mg/dL",
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    Text(
                      "Calibrated At: ${cal.calibratedAt.hour.toString().padLeft(2, '0')}:${cal.calibratedAt.minute.toString().padLeft(2, '0')}",
                      style: const TextStyle(color: Colors.white54, fontSize: 11),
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
