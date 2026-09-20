import 'package:flutter/material.dart';

class AppLocaleState extends ChangeNotifier {
  Locale _locale = const Locale('en');

  Locale get locale => _locale;

  bool get isAmharic => _locale.languageCode == 'am';

  void toggleLocale() {
    _locale = isAmharic ? const Locale('en') : const Locale('am');
    notifyListeners();
  }

  void setLocale(Locale locale) {
    if (_locale == locale) return;
    _locale = locale;
    notifyListeners();
  }
}
