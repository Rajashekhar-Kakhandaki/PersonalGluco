import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/glucose_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/calibration_screen.dart';
import 'screens/analytics_screen.dart';
import 'screens/device_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => GlucoseProvider()),
      ],
      child: const PersonalGlucoApp(),
    ),
  );
}

class PersonalGlucoApp extends StatelessWidget {
  const PersonalGlucoApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "PersonalGluco-AI",
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: const Color(0xFF0284C7),
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        fontFamily: 'Roboto',
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({Key? key}) : super(key: key);

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool? _isLoggedIn;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    final loggedIn = await AuthService.isLoggedIn();
    if (loggedIn) {
      final isDemo = await AuthService.isDemoUser();
      if (mounted) {
        context.read<GlucoseProvider>().setDemoMode(isDemo);
      }
    }
    if (mounted) {
      setState(() => _isLoggedIn = loggedIn);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoggedIn == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF0F172A),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.monitor_heart, color: Color(0xFF38BDF8), size: 48),
              SizedBox(height: 16),
              CircularProgressIndicator(color: Color(0xFF38BDF8)),
            ],
          ),
        ),
      );
    }

    return _isLoggedIn! ? const MainNavigationShell() : const LoginScreen();
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({Key? key}) : super(key: key);

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    DashboardScreen(),
    CalibrationScreen(),
    AnalyticsScreen(),
    DeviceScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Colors.white10, width: 0.8)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          backgroundColor: const Color(0xFF1E293B),
          selectedItemColor: const Color(0xFF38BDF8),
          unselectedItemColor: Colors.white38,
          selectedFontSize: 11,
          unselectedFontSize: 11,
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.monitor_heart),
              label: "Dashboard",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.tune),
              label: "Calibration",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.analytics_outlined),
              label: "Analytics",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.bluetooth),
              label: "Wearable",
            ),
          ],
        ),
      ),
    );
  }
}
