import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:larnes_mobile/core/auth/auth_scope.dart';
import 'package:larnes_mobile/core/api/register_api.dart';
import 'package:larnes_mobile/features/auth/auth_flow_labels.dart';
import 'package:larnes_mobile/features/auth/models/register_flow.dart';
import 'package:larnes_mobile/features/auth/theme/auth_theme.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_buttons.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_text_field.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_web_flow_shell.dart';
import 'package:larnes_mobile/l10n/l10n_extensions.dart';

class RegisterContactScreen extends StatefulWidget {
  const RegisterContactScreen({super.key, required this.accountType});

  final RegisterAccountType accountType;

  @override
  State<RegisterContactScreen> createState() => _RegisterContactScreenState();
}

class _RegisterContactScreenState extends State<RegisterContactScreen> {
  RegisterContactChannel _channel = RegisterContactChannel.sms;
  final _phone = TextEditingController();
  final _email = TextEditingController();
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final l10n = context.l10n;
    if (_phone.text.trim().isEmpty || _email.text.trim().isEmpty) {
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
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          channel: _channel,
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
    final isPhone = _channel == RegisterContactChannel.sms;

    return AuthWebFlowShell(
      onBack: () => context.pop(),
      stepLabels: registerWizardStepLabels(context),
      currentStep: 1,
      stepTitle: l10n.registerContactStepTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) AuthErrorBanner(message: _error!),
          Directionality(
            textDirection: TextDirection.ltr,
            child: AuthInput(
              controller: _phone,
              label: l10n.registrationPhoneLabel,
              readOnly: _isSubmitting,
              autofillHints: const [AutofillHints.telephoneNumber],
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
            ),
          ),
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
            label: isPhone ? l10n.getCodeButton : l10n.registrationGetEmailCode,
            isLoading: _isSubmitting,
            useWebAuthStyle: true,
            onPressed: _isSubmitting ? null : _continue,
          ),
          TextButton(
            onPressed: _isSubmitting
                ? null
                : () => setState(() {
                    _channel = isPhone
                        ? RegisterContactChannel.email
                        : RegisterContactChannel.sms;
                    _error = null;
                  }),
            child: Text(
              isPhone
                  ? l10n.registrationEmailChoice
                  : l10n.registrationAutoChoice,
            ),
          ),
        ],
      ),
    );
  }
}
