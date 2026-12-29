import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/core/auth/auth_session.dart';
import 'package:larnes_mobile/core/auth/external_login.dart';
import 'package:larnes_mobile/core/config/release_domains.dart';
import 'package:larnes_mobile/core/locale/locale_controller.dart';
import 'package:larnes_mobile/core/locale/locale_scope.dart';
import 'package:larnes_mobile/features/auth/screens/login_screen.dart';
import 'package:larnes_mobile/features/auth/widgets/login_identifier.dart';
import 'package:larnes_mobile/l10n/app_localizations.dart';

Future<void> showLogin(
  WidgetTester tester,
  String locale, [
  ExternalLogin? login,
]) async {
  await tester.pumpWidget(
    LocaleScope(
      localeController: LocaleController(),
      child: MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LoginScreen(authSession: AuthSession(externalLogin: login)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.byType(LoginIdentifier), findsOneWidget);
}

void main() {
  testWidgets('unsigned build stays on ordinary login', (tester) async {
    await showLogin(tester, 'en');
    expect(find.text('Google'), findsNothing);
    expect(find.text('Yandex ID'), findsNothing);
  });

  for (final locale in ['ru', 'en']) {
    for (final provider in ExternalProvider.values) {
      testWidgets('server chooses ${provider.name} in $locale, recheck on tap', (
        tester,
      ) async {
        final calls = <String>[];
        final starts = <ExternalProvider>[];
        var allowed = true;
        final login = ExternalLogin(
          postAttested: (url, body) async {
            calls.add('$url $body');
            return {
              'status': 'success',
              'providers': [if (allowed) provider.name],
            };
          },
          start: (name, language) async {
            expect(language, locale);
            starts.add(name);
          },
        );
        await showLogin(tester, locale, login);
        final yandex = locale == 'ru' ? 'Яндекс ID' : 'Yandex ID';
        final isGoogle = provider == ExternalProvider.google;
        final button = find.text(isGoogle ? 'Google' : yandex);
        expect(button, findsOneWidget);
        expect(find.text(isGoogle ? yandex : 'Google'), findsNothing);
        expect(
          calls.single,
          '${ReleaseDomains.mobileApi}/api/mobile/auth/external/v1/options {}',
        );
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(starts, [provider]);
        allowed = false;
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(starts, [provider]);
        expect(button, findsNothing);
      });
    }
  }

  test('invalid and mixed replies never select a fallback', () async {
    for (final reply in [
      null,
      {
        'status': 'error',
        'providers': ['google'],
      },
      {
        'status': 'success',
        'providers': ['google', 'yandex'],
      },
      {
        'status': 'success',
        'providers': ['vk'],
      },
      {
        'status': 'success',
        'providers': ['apple'],
      },
      {'status': 'success', 'providers': 'google'},
    ]) {
      final login = ExternalLogin(
        postAttested: (url, body) async =>
            reply ?? (throw Exception('offline')),
        start: (provider, language) async => fail('unexpected start'),
      );
      expect(await login.option(), isNull);
    }
  });
}
