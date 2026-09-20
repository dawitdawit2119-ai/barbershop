import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the UI locale (English / Amharic), persists it across launches and keeps
/// `Intl.defaultLocale` in step so dates and numbers follow the same choice.
class AppLocaleState extends ChangeNotifier {
  static const _prefsKey = 'app_locale';

  Locale _locale = const Locale('en');

  Locale get locale => _locale;

  bool get isAmharic => _locale.languageCode == 'am';

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_prefsKey);
      if (code == 'am' || code == 'en') {
        _locale = Locale(code!);
        Intl.defaultLocale = code;
        notifyListeners();
      }
    } catch (_) {
      // Preferences unavailable: stay on the default locale.
    }
  }

  void toggleLocale() {
    setLocale(isAmharic ? const Locale('en') : const Locale('am'));
  }

  void setLocale(Locale locale) {
    if (_locale == locale) return;
    _locale = locale;
    Intl.defaultLocale = locale.languageCode;
    notifyListeners();
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setString(_prefsKey, locale.languageCode))
        .catchError((_) => false);
  }
}
