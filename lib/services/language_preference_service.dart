import 'package:shared_preferences/shared_preferences.dart';

class LanguagePreferenceService {
  static const String _languageKey = 'diary_language';

  static const String defaultLanguage = 'english';

  Future<String> getLanguage() async {
    final prefs = await SharedPreferences.getInstance();

    return prefs.getString(_languageKey) ?? defaultLanguage;
  }

  Future<void> setLanguage(String language) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_languageKey, language);
  }
}