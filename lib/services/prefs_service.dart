import 'package:shared_preferences/shared_preferences.dart';

class PrefsService {
  PrefsService._();
  static final PrefsService instance = PrefsService._();

  static const String _keyInitialBudget = 'initial_budget';
  static const String _keyRemindersEnabled = 'reminders_enabled';

  Future<double> getInitialBudget() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_keyInitialBudget) ?? 0.0;
  }

  Future<void> setInitialBudget(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keyInitialBudget, value < 0 ? 0.0 : value);
  }

  Future<bool> getRemindersEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyRemindersEnabled) ?? true;
  }

  Future<void> setRemindersEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyRemindersEnabled, enabled);
  }
}
