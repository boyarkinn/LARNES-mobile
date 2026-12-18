import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:larnes_mobile/core/locale/locale_scope.dart';
import 'package:larnes_mobile/l10n/app_localizations.dart';
import 'package:larnes_mobile/l10n/registration_ar.dart';

/// Scope Arabic and RTL to authentication. Existing cabinets retain their supported language.
class RegistrationLocale extends InheritedWidget {
  RegistrationLocale({super.key, required Widget child})
    : super(child: _LocalizedRegistration(content: child));
  static bool maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RegistrationLocale>() != null;
  @override
  bool updateShouldNotify(RegistrationLocale oldWidget) => false;
}

class _LocalizedRegistration extends StatelessWidget {
  const _LocalizedRegistration({required this.content});
  final Widget content;
  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    locale: LocaleScope.of(context).registrationLocale,
    delegates: const [_RegistrationDelegate()],
    child: content,
  );
}

class _RegistrationDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _RegistrationDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ar';
  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(RegistrationArabic());
  @override
  bool shouldReload(_RegistrationDelegate old) => false;
}
