import 'package:shared_preferences/shared_preferences.dart';

/// Thin wrapper around [SharedPreferences] so the rest of the app never has
/// to think about key names. Everything the game needs to remember (best
/// score, whether the tutorial was shown) lives purely on-device — no
/// network access is ever required for gameplay.
class PrefsService {
  PrefsService._(this._prefs);

  final SharedPreferences _prefs;

  static PrefsService? _instance;

  static Future<PrefsService> instance() async {
    if (_instance != null) return _instance!;
    final prefs = await SharedPreferences.getInstance();
    _instance = PrefsService._(prefs);
    return _instance!;
  }

  static const _keyBestScore = 'best_score';
  static const _keyTutorialSeen = 'tutorial_seen';

  int get bestScore => _prefs.getInt(_keyBestScore) ?? 0;

  Future<bool> submitScore(int score) async {
    if (score > bestScore) {
      await _prefs.setInt(_keyBestScore, score);
      return true;
    }
    return false;
  }

  bool get tutorialSeen => _prefs.getBool(_keyTutorialSeen) ?? false;

  Future<void> markTutorialSeen() => _prefs.setBool(_keyTutorialSeen, true);
}
