import 'package:shared_preferences/shared_preferences.dart';

/// Authentication and Persistent Session Management Service for PersonalGluco-AI
class AuthService {
  static const String _keyIsLoggedIn = 'auth_is_logged_in';
  static const String _keyUserEmail = 'auth_user_email';
  static const String _keyUserName = 'auth_user_name';
  static const String _keyLoginTimestamp = 'auth_login_timestamp';
  static const String _keyRememberMe = 'auth_remember_me';
  static const String _keyIsDemoMode = 'auth_is_demo_mode';

  /// Checks if a valid persistent session exists
  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsLoggedIn) ?? false;
  }

  /// Checks if current session is in Demo / Evaluator Mode
  static Future<bool> isDemoUser() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsDemoMode) ?? false;
  }

  /// Gets stored user profile information
  static Future<Map<String, dynamic>> getUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final isDemo = prefs.getBool(_keyIsDemoMode) ?? false;

    return {
      'name': prefs.getString(_keyUserName) ?? (isDemo ? 'Evaluation Reviewer' : 'My Health Profile'),
      'email': prefs.getString(_keyUserEmail) ?? (isDemo ? 'evaluator@gluco.ai' : 'user@personalg.ai'),
      'targetRange': '70 - 180 mg/dL',
      'isDemo': isDemo,
      'loginTime': prefs.getString(_keyLoginTimestamp) ?? 'Active Session',
    };
  }

  /// Authenticates user and saves persistent session credentials
  static Future<bool> login({
    required String email,
    required String password,
    String? name,
    bool rememberMe = true,
    bool isDemoMode = false,
  }) async {
    // Basic validation
    if (email.trim().isEmpty || password.trim().isEmpty) {
      return false;
    }

    if (password.trim().length < 4) {
      return false;
    }

    final prefs = await SharedPreferences.getInstance();

    final cleanEmail = email.trim();
    final displayName = name ?? (isDemoMode ? 'Evaluation Reviewer' : _deriveNameFromEmail(cleanEmail));

    if (rememberMe) {
      await prefs.setBool(_keyIsLoggedIn, true);
      await prefs.setString(_keyUserEmail, cleanEmail);
      await prefs.setString(_keyUserName, displayName);
      await prefs.setString(_keyLoginTimestamp, DateTime.now().toIso8601String());
      await prefs.setBool(_keyRememberMe, true);
      await prefs.setBool(_keyIsDemoMode, isDemoMode);
    }

    return true;
  }

  /// Clears the session on explicit user logout
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsLoggedIn, false);
    await prefs.remove(_keyUserEmail);
    await prefs.remove(_keyUserName);
    await prefs.remove(_keyLoginTimestamp);
    await prefs.remove(_keyRememberMe);
    await prefs.remove(_keyIsDemoMode);
  }

  static String _deriveNameFromEmail(String email) {
    if (email.contains('@')) {
      final prefix = email.split('@').first;
      if (prefix.isNotEmpty) {
        return prefix[0].toUpperCase() + prefix.substring(1);
      }
    }
    return 'Personal User';
  }
}
