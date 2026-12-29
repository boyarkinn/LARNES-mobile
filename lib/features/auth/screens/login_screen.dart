import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:larnes_mobile/core/api/auth_api.dart';
import 'package:larnes_mobile/core/auth/auth_session.dart';
import 'package:larnes_mobile/core/auth/external_login.dart';
import 'package:larnes_mobile/core/kiosk/kiosk_scope.dart';
import 'package:larnes_mobile/core/locale/locale_scope.dart';
import 'package:larnes_mobile/core/routing/home_path_mapper.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_buttons.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_header.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_scaffold.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_text_field.dart';
import 'package:larnes_mobile/features/auth/widgets/login_identifier.dart';
import 'package:larnes_mobile/features/auth/theme/auth_theme.dart';
import 'package:larnes_mobile/l10n/l10n_extensions.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.authSession, this.redirectPath});

  final AuthSession authSession;
  final String? redirectPath;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;
  bool _rememberMe = false;
  String? _error;

  Future<ExternalProvider?>? _option;

  void _refreshOption() {
    _option = widget.redirectPath == null && !widget.authSession.isAuthenticated
        ? widget.authSession.externalLogin?.option()
        : null;
  }

  @override
  void initState() {
    super.initState();
    _refreshOption();
  }

  @override
  void didUpdateWidget(LoginScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.authSession != oldWidget.authSession ||
        widget.redirectPath != oldWidget.redirectPath) {
      _refreshOption();
    }
  }

  Future<void> _startExternal(ExternalProvider provider) async {
    final login = widget.authSession.externalLogin;
    if (_isSubmitting || login == null || widget.authSession.isAuthenticated) {
      return;
    }
    final locale = Localizations.localeOf(context).languageCode;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      if (await login.option() != provider ||
          !mounted ||
          widget.authSession.externalLogin != login ||
          widget.authSession.isAuthenticated ||
          widget.redirectPath != null) {
        return;
      }
      await login.start(provider, locale);
    } catch (_) {
      if (mounted) setState(() => _error = context.l10n.loginFailed);
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _refreshOption();
        });
      }
    }
  }

  @override
  void dispose() {
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final locale = Localizations.localeOf(context).languageCode;
      final outcome = await widget.authSession.login(
        login: _loginController.text.trim(),
        password: _passwordController.text,
        locale: locale,
        rememberMe: _rememberMe,
      );
      if (!mounted) {
        return;
      }

      if (outcome is DeviceEnrollmentLoginOutcome) {
        TextInput.finishAutofillContext(shouldSave: false);
        if (widget.authSession.isAuthenticated) {
          await widget.authSession.logout();
        }
        if (!mounted) return;
        await KioskScope.of(context).persistDeviceToken(outcome.deviceToken);
        if (!mounted) {
          return;
        }
        context.go('/kiosk');
        return;
      }

      final userOutcome = outcome as UserLoginOutcome;
      TextInput.finishAutofillContext(shouldSave: true);
      final saved = userOutcome.user.interfaceLocale;
      if (saved != null && (saved == 'en' || saved == 'ru')) {
        await LocaleScope.read(context).applyAccountLocale(saved);
      }
      if (!mounted) return;
      final redirect = widget.redirectPath?.trim();
      context.go(
        resolvePostAuthDestination(
          accountType: widget.authSession.user?.accountType,
          homePath: userOutcome.homePath,
          familySetupComplete: widget.authSession.familySetupComplete,
          redirectPath: redirect,
        ),
      );
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = context.l10n.loginFailed);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return AuthScaffold(
      variant: AuthScaffoldVariant.web,
      centerContent: true,
      child: AutofillGroup(
        onDisposeAction: AutofillContextAction.cancel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthCompactKicker(text: l10n.loginEyebrow),
            if (_error != null) AuthErrorBanner(message: _error!),
            if (_option != null)
              FutureBuilder<ExternalProvider?>(
                future: _option,
                builder: (context, snapshot) {
                  final provider = snapshot.data;
                  if (snapshot.connectionState != ConnectionState.done ||
                      provider == null || widget.authSession.isAuthenticated) {
                    return const SizedBox.shrink();
                  }
                  final russian = Localizations.localeOf(context).languageCode == 'ru';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AuthMetrics.formGap),
                    child: AuthSecondaryButton(
                      label: switch (provider) {
                        ExternalProvider.google => 'Google',
                        ExternalProvider.yandex => russian ? 'Яндекс ID' : 'Yandex ID',
                      },
                      onPressed: _isSubmitting ? null : () => _startExternal(provider),
                    ),
                  );
                },
              ),
            LoginIdentifier(controller: _loginController, busy: _isSubmitting),
            const SizedBox(height: AuthMetrics.formGap),
            AuthInput(
              controller: _passwordController,
              label: l10n.passwordLabel,
              obscureText: true,
              enablePasswordToggle: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _isSubmitting ? null : _submit(),
            ),
            // The touch row adds 13px around its 18px contents on each side.
            const SizedBox(height: AuthMetrics.formGap - 13),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                IntrinsicWidth(
                  child: AuthTextLink(
                    label: l10n.forgotPassword,
                    align: Alignment.centerLeft,
                    useWebAuthStyle: true,
                    onPressed: () => context.push(
                      authPath('/password-reset', widget.redirectPath),
                    ),
                  ),
                ),
                MergeSemantics(
                  child: InkWell(
                    onTap: _isSubmitting
                        ? null
                        : () => setState(() => _rememberMe = !_rememberMe),
                    borderRadius: BorderRadius.circular(AuthRadii.input),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(width: 4),
                          SizedBox.square(
                            dimension: 18,
                            child: Checkbox(
                              value: _rememberMe,
                              activeColor: AuthColors.cobaltDeep,
                              checkColor: Colors.white,
                              side: const BorderSide(
                                color: AuthColors.cobaltDeep,
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: _isSubmitting
                                  ? null
                                  : (value) => setState(
                                      () => _rememberMe = value ?? false,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l10n.rememberMe,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _isSubmitting
                                  ? AuthColors.muted
                                  : AuthColors.cobaltDeep,
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AuthMetrics.formGap - 13),
            AuthPrimaryButton(
              label: _isSubmitting ? l10n.loginPending : l10n.signInButton,
              isLoading: _isSubmitting,
              useWebAuthStyle: true,
              onPressed: _isSubmitting ? null : _submit,
            ),
            AuthFormFoot(
              leadText: l10n.loginNoAccount,
              linkLabel: l10n.loginRegisterLink,
              onLinkPressed: () => context.push(registrationPath(widget.redirectPath)),
            ),
          ],
        ),
      ),
    );
  }
}
