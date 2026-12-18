import 'dart:async';

import 'package:flutter/material.dart';
import 'package:larnes_mobile/core/routing/home_path_mapper.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:larnes_mobile/core/api/password_reset_api.dart';
import 'package:larnes_mobile/core/auth/auth_scope.dart';
import 'package:larnes_mobile/features/auth/auth_flow_labels.dart';
import 'package:larnes_mobile/features/auth/models/password_reset_flow.dart';
import 'package:larnes_mobile/features/auth/theme/auth_theme.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_buttons.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_text_field.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_web_flow_shell.dart';
import 'package:larnes_mobile/features/auth/widgets/otp_input.dart';
import 'package:larnes_mobile/l10n/l10n_extensions.dart';

class PasswordResetOtpScreen extends StatefulWidget {
  const PasswordResetOtpScreen({super.key, required this.flow});

  final PasswordResetFlowData flow;

  @override
  State<PasswordResetOtpScreen> createState() => _PasswordResetOtpScreenState();
}

class _PasswordResetOtpScreenState extends State<PasswordResetOtpScreen> {
  final _otpController = TextEditingController();
  bool _isSubmitting = false;
  bool _isResending = false;
  String? _error;
  String? _successMessage;
  int _secondsLeft = 60;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _secondsLeft = 60);
    final deadline = DateTime.now().add(const Duration(seconds: 60));
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final left = (deadline.difference(DateTime.now()).inMilliseconds / 1000)
          .ceil();
      if (left <= 0) timer.cancel();
      if (mounted) setState(() => _secondsLeft = left > 0 ? left : 0);
    });
  }

  String _maskContact(String contact) {
    if (widget.flow.channel == PasswordResetChannel.email) {
      final parts = contact.split('@');
      if (parts.length != 2 || parts[0].length < 2) {
        return contact;
      }
      return '${parts[0].substring(0, 2)}***@${parts[1]}';
    }
    if (contact.length < 6) {
      return contact;
    }
    return '${contact.substring(0, contact.length - 4)}****';
  }

  Future<void> _continue() async {
    final l10n = context.l10n;
    final code = _otpController.text.trim();
    if (code.length < 6) {
      setState(() => _error = l10n.enterSixDigitCode);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
      _successMessage = null;
    });

    try {
      final locale = Localizations.localeOf(context).languageCode;
      final verificationToken = await AuthScope.of(context).passwordResetApi
          .verifyOtp(contact: widget.flow.contact, code: code, locale: locale);
      if (!mounted) {
        return;
      }
      final expired = await context.push<String>(
        authPath(
          '/password-reset/password',
          GoRouterState.of(context).uri.queryParameters['from'],
        ),
        extra: widget.flow.copyWith(verificationToken: verificationToken),
      );
      if (!mounted) return;
      _otpController.clear();
      setState(() {
        _error = expired;
        _secondsLeft = 0;
        _cooldownTimer?.cancel();
      });
    } on PasswordResetApiException catch (error) {
      if (!mounted) return;
      _otpController.clear();
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = l10n.verifyCodeFailed);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _resend() async {
    final l10n = context.l10n;

    setState(() {
      _isResending = true;
      _error = null;
      _successMessage = null;
    });

    try {
      final locale = Localizations.localeOf(context).languageCode;
      await AuthScope.of(context).passwordResetApi.resendOtp(
        contact: widget.flow.contact,
        locale: locale,
      );
      if (!mounted) {
        return;
      }
      _otpController.clear();
      setState(() => _successMessage = l10n.passwordResetOtpResent);
      _startCooldown();
    } on PasswordResetApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = l10n.resendFailed);
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canResend = _secondsLeft == 0 && !_isResending && !_isSubmitting;
    final maskedContact = _maskContact(widget.flow.contact);
    final subtitle = widget.flow.channel == PasswordResetChannel.email
        ? l10n.passwordResetOtpHintEmail(maskedContact)
        : l10n.passwordResetOtpHintSms(maskedContact);

    return AuthWebFlowShell(
      onBack: () => context.canPop()
          ? context.pop()
          : context.go(
              authPath(
                '/login',
                GoRouterState.of(context).uri.queryParameters['from'],
              ),
            ),
      stepLabels: passwordResetStepLabels(context),
      currentStep: 2,
      stepTitle: l10n.passwordResetOtpStepTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            subtitle,
            style: GoogleFonts.inter(
              fontSize: 14,
              height: 1.45,
              color: AuthColors.muted,
            ),
          ),
          const SizedBox(height: AuthMetrics.formGap),
          if (_error != null) AuthErrorBanner(message: _error!),
          if (_successMessage != null)
            AuthSuccessBanner(message: _successMessage!),
          OtpInput(controller: _otpController, useWebAuthStyle: true),
          const SizedBox(height: 12),
          if (canResend)
            AuthTextLink(
              label: l10n.resendCode,
              useWebAuthStyle: true,
              onPressed: _resend,
            )
          else
            Text(
              l10n.resendCooldown(_secondsLeft),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AuthColors.muted,
              ),
            ),
          const SizedBox(height: AuthMetrics.formGap),
          AuthPrimaryButton(
            label: l10n.registerWizardOtpSubmit,
            isLoading: _isSubmitting,
            useWebAuthStyle: true,
            onPressed: _isSubmitting || _isResending ? null : _continue,
          ),
          const SizedBox(height: 8),
          AuthTextLink(
            label: l10n.passwordResetBackToLogin,
            useWebAuthStyle: true,
            onPressed: () => context.go(
              authPath(
                '/login',
                GoRouterState.of(context).uri.queryParameters['from'],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
