import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/app/theme/parent_theme.dart';
import 'package:larnes_mobile/core/locale/locale_controller.dart';
import 'package:larnes_mobile/core/locale/locale_scope.dart';
import 'package:larnes_mobile/features/auth/models/register_flow.dart';
import 'package:larnes_mobile/features/auth/registration_locale.dart';
import 'package:larnes_mobile/features/auth/screens/register_contact_screen.dart';
import 'package:larnes_mobile/features/auth/theme/auth_theme.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_buttons.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_text_field.dart';
import 'package:larnes_mobile/features/auth/widgets/otp_input.dart';
import 'package:larnes_mobile/features/parent/widgets/account/desk_text_field.dart';
import 'package:larnes_mobile/l10n/app_localizations.dart';

void main() {
  test('DeskTextField focused border uses ParentColors.shell', () {
    final decoration = DeskTextField.inputDecoration();
    final focusedBorder = decoration.focusedBorder! as OutlineInputBorder;

    expect(focusedBorder.borderSide.color, ParentColors.shell);
  });

  testWidgets('AuthInput focused border uses AuthColors.cobalt', (
    tester,
  ) async {
    final localeController = LocaleController();
    final controller = TextEditingController();

    await tester.pumpWidget(
      LocaleScope(
        localeController: localeController,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AuthInput(controller: controller, label: 'Password'),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    final focusedBorder =
        field.decoration!.focusedBorder! as OutlineInputBorder;
    expect(focusedBorder.borderSide.color, AuthColors.cobalt);
  });

  testWidgets('AuthInput password toggle switches visibility', (tester) async {
    final localeController = LocaleController();
    final controller = TextEditingController(text: 'secret');

    await tester.pumpWidget(
      LocaleScope(
        localeController: localeController,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AuthInput(
              controller: controller,
              label: 'Password',
              obscureText: true,
              enablePasswordToggle: true,
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
  });

  testWidgets('OtpInput renders six digit cells', (tester) async {
    final controller = TextEditingController();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: OtpInput(controller: controller)),
      ),
    );

    expect(find.byType(TextField), findsNWidgets(6));
    await tester.enterText(find.byType(TextField).at(2), '٠١٢-۳۴۵');
    await tester.pump();
    expect(controller.text, '012345');
    expect(
      tester.widget<TextField>(find.byType(TextField).first).autofillHints,
      contains(AutofillHints.oneTimeCode),
    );
    controller.clear();
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, '12');
    await tester.enterText(find.byType(TextField).at(2), '3');
    expect(controller.text, '123');
    await tester.enterText(find.byType(TextField).at(2), '');
    expect(controller.text, '12');
  });

  testWidgets('Registration offers only the available delivery channels', (
    tester,
  ) async {
    await tester.pumpWidget(
      LocaleScope(
        localeController: LocaleController(),
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('ru'),
          home: RegisterContactScreen(accountType: RegisterAccountType.parent),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(
      tester.element(find.byType(RegisterContactScreen)),
    )!;
    final fields = find.byType(TextField);
    await tester.enterText(fields.last, 'test@example.test');
    await tester.pump();
    expect(find.text(l10n.registrationGetEmailCode), findsOneWidget);
    expect(find.text(l10n.getCodeButton), findsNothing);
    await tester.enterText(fields.first, '+79991112233');
    await tester.pump();
    expect(find.text(l10n.getCodeButton), findsOneWidget);
    expect(find.text(l10n.registrationGetEmailCode), findsOneWidget);
    await tester.enterText(fields.last, '');
    await tester.pump();
    expect(find.text(l10n.registrationGetEmailCode), findsNothing);
  });

  test('School registration keeps both contacts after verification', () {
    const initial = RegisterFlowData(
      accountType: RegisterAccountType.networkOwner,
      phone: '+79991112233',
      email: 'owner@example.test',
    );
    final verified = initial.copyWith(
      channel: RegisterContactChannel.email,
      contact: initial.email,
      verificationToken: 'token',
    );
    expect(verified.registrationContact, {
      'registrationVersion': 2,
      'accountType': 'network_owner',
      'phone': initial.phone,
      'email': initial.email,
      'channel': 'email',
      'contact': initial.email,
    });
  });

  testWidgets('Arabic registration is RTL without changing cabinet language', (
    tester,
  ) async {
    final localeController = LocaleController();
    await localeController.setRegistrationLocale(const Locale('ar'));
    await tester.pumpWidget(
      LocaleScope(
        localeController: localeController,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RegistrationLocale(
            child: Builder(
              builder: (context) =>
                  Text(AppLocalizations.of(context)!.registerContactStepTitle),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      Directionality.of(tester.element(find.text('بيانات التواصل'))),
      TextDirection.rtl,
    );
    expect(localeController.locale.languageCode, 'ru');
    await localeController.setRegistrationLocale(const Locale('ru'));
    await tester.pumpAndSettle();
    expect(find.text('بيانات التواصل'), findsNothing);
  });

  testWidgets('AuthPrimaryButton web style renders label', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AuthPrimaryButton(
            label: 'Continue',
            useWebAuthStyle: true,
            onPressed: () {},
          ),
        ),
      ),
    );

    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('AuthPrimaryButton legacy uses ParentScaleTap when enabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AuthPrimaryButton(label: 'Continue', onPressed: () {}),
        ),
      ),
    );

    expect(find.byType(ParentScaleTap), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });
}
