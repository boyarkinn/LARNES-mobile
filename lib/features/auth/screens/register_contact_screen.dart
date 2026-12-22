import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:larnes_mobile/core/auth/auth_scope.dart';
import 'package:larnes_mobile/core/api/register_api.dart';
import 'package:larnes_mobile/features/auth/auth_flow_labels.dart';
import 'package:larnes_mobile/features/auth/models/register_flow.dart';
import 'package:larnes_mobile/features/auth/theme/auth_theme.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_buttons.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_text_field.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_phone_input.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_web_flow_shell.dart';
import 'package:larnes_mobile/l10n/l10n_extensions.dart';

class RegisterContactScreen extends StatefulWidget {
  const RegisterContactScreen({super.key, required this.accountType, this.redirectPath});

  final String? redirectPath;

  final RegisterAccountType accountType;

  @override
  State<RegisterContactScreen> createState() => _RegisterContactScreenState();
}

class _RegisterContactScreenState extends State<RegisterContactScreen> {
  final _phone = TextEditingController();
  final _email = TextEditingController();
  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _phone.addListener(_contactsChanged);
    _email.addListener(_contactsChanged);
  }

  void _contactsChanged() => setState(() => _error = null);

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _continue(RegisterContactChannel channel) async {
    final l10n = context.l10n;
    if (_phone.text.trim().isEmpty && _email.text.trim().isEmpty) {
      if (mounted) setState(() => _error = l10n.enterContact);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final locale = Localizations.localeOf(context).languageCode;
      final flow = await AuthScope.of(context).registerApi.sendOtp(
        flow: RegisterFlowData(
          accountType: widget.accountType,
          redirectPath: widget.redirectPath,
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          channel: channel,
        ),
        locale: locale,
      );
      if (!mounted) return;
      context.push(
        '/register/${widget.accountType.routeSlug}/otp',
        extra: flow,
      );
    } on RegisterApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.requestFailed);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasPhone = _phone.text.trim().isNotEmpty;
    final hasEmail = _email.text.trim().isNotEmpty;
    final primary = hasEmail && !hasPhone
        ? RegisterContactChannel.email
        : RegisterContactChannel.sms;

    return AuthWebFlowShell(
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/register');
        }
      },
      stepLabels: registerWizardStepLabels(context),
      currentStep: 1,
      stepTitle: l10n.registerContactStepTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) AuthErrorBanner(message: _error!),
          AuthPhoneInput(controller: _phone, busy: _isSubmitting),
          const SizedBox(height: AuthMetrics.formGap),
          Directionality(
            textDirection: TextDirection.ltr,
            child: AuthInput(
              controller: _email,
              label: l10n.emailLabel,
              readOnly: _isSubmitting,
              autofillHints: const [AutofillHints.email],
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
            ),
          ),
          const SizedBox(height: AuthMetrics.formGap),
          AuthPrimaryButton(
            label: primary == RegisterContactChannel.email
                ? l10n.registrationGetEmailCode
                : l10n.getCodeButton,
            isLoading: _isSubmitting,
            useWebAuthStyle: true,
            onPressed: _isSubmitting ? null : () => _continue(primary),
          ),
          if (hasPhone && hasEmail)
            TextButton(
              onPressed: _isSubmitting
                  ? null
                  : () => _continue(RegisterContactChannel.email),
              child: Text(l10n.registrationGetEmailCode),
            ),
        ],
      ),
    );
  }
}
