import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocaleController extends ChangeNotifier {
  LocaleController({this.onAccountLocale});

  static const _prefKey = 'locale_code';

  final Future<void> Function(String code)? onAccountLocale;
  Locale _locale = const Locale('ru');
  bool _isLoaded = false;
  bool _arabicRegistration = false;
  Locale get registrationLocale =>
      _arabicRegistration ? const Locale('ar') : _locale;

  Future<void> setRegistrationLocale(Locale value) async {
    _arabicRegistration = value.languageCode == 'ar';
    if (!_arabicRegistration && value != _locale) {
      await setLocale(value);
    } else {
      notifyListeners();
    }
  }

  Locale get locale => _locale;
  String get localeCode => _locale.languageCode;
  bool get isLoaded => _isLoaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_prefKey);
    if (code == 'en' || code == 'ru') {
      _locale = Locale(code!);
    }
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> setLocale(Locale locale) async {
    _arabicRegistration = false;
    if (_locale == locale) {
      return;
    }
    _locale = locale;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, locale.languageCode);
    await onAccountLocale?.call(locale.languageCode);
  }

  /// Язык с сервера после входа. На телефоне есть только русский и английский.
  Future<void> applyAccountLocale(String code) async {
    if (code != 'en' && code != 'ru') return;
    if (_locale.languageCode == code) return;
    _locale = Locale(code);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, code);
  }
}
