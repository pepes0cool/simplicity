import 'package:shared_preferences/shared_preferences.dart';

class AppIntroService {
  AppIntroService._();

  static const _seenKey = 'app_intro.seen.v1';
  static const _pendingKey = 'app_intro.pending_after_signup.v1';

  static Future<void> markPendingAfterSignup() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_seenKey) == true) return;
    await prefs.setBool(_pendingKey, true);
  }

  static Future<bool> shouldShowAfterSignup() async {
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool(_seenKey) ?? false;
    final pending = prefs.getBool(_pendingKey) ?? false;
    return pending && !seen;
  }

  static Future<void> complete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_seenKey, true);
    await prefs.remove(_pendingKey);
  }
}
