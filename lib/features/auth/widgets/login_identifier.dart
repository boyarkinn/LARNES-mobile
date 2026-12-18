import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_text_field.dart';
import 'package:larnes_mobile/l10n/l10n_extensions.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

final _phoneText = RegExp(r'^\+?[\d٠-٩۰-۹()\s-]+$');

/// A display hint only. The original username is still accepted if parsing fails.
PhoneNumber? loginPhone(String value) {
  final text = value.trim();
  if (text.length < 4 || text.length > 48 || !_phoneText.hasMatch(text)) {
    return null;
  }
  final digits = text.replaceAllMapped(
    RegExp('[٠-٩۰-۹]'),
    (match) => (match[0]!.codeUnitAt(0) & 15).toString(),
  );
  try {
    final number = PhoneNumber.parse(digits, callerCountry: IsoCode.RU);
    if (!number.isValid()) return null;
    final raw = digits.replaceAll(RegExp(r'\D'), '');
    // Only display a number when all input digits have been accounted for.
    if (digits.startsWith('+')) {
      if (number.international != '+$raw') return null;
    } else if (number.countryCode != '7' ||
        (raw != number.nsn &&
            raw != '8${number.nsn}' &&
            raw != '7${number.nsn}')) {
      return null;
    }
    return number;
  } on PhoneNumberException {
    return null;
  }
}

String _flag(IsoCode country) =>
    String.fromCharCodes(country.name.codeUnits.map((c) => 0x1f1e6 + c - 65));

TextEditingValue _format(TextEditingValue value) {
  if (!value.composing.isCollapsed) return value;
  final number = loginPhone(value.text);
  if (number == null) return value;
  final text = number.format();
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );
}

class LoginIdentifier extends StatelessWidget {
  const LoginIdentifier({
    super.key,
    required this.controller,
    required this.busy,
  });

  final TextEditingController controller;
  final bool busy;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    onFocusChange: (focused) {
      if (!focused && !busy) controller.value = _format(controller.value);
    },
    child: ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final number = loginPhone(value.text);
        return AuthInput(
          controller: controller,
          label: context.l10n.loginFieldLabel,
          readOnly: busy,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.username],
          inputFormatters: [
            TextInputFormatter.withFunction((before, after) {
              // Keep the caret in place for edits and allow numeric usernames.
              final replaced =
                  before.selection.isValid && !before.selection.isCollapsed;
              if (!after.text.startsWith('+') ||
                  (!replaced && after.text.length <= before.text.length) ||
                  !after.composing.isCollapsed ||
                  after.selection.extentOffset != after.text.length) {
                return after;
              }
              if (after.text.startsWith(before.text) &&
                  !_phoneText.hasMatch(after.text) &&
                  loginPhone(before.text) != null) {
                final text =
                    before.text.replaceAll(RegExp(r'\s'), '') +
                    after.text.substring(before.text.length);
                return TextEditingValue(
                  text: text,
                  selection: TextSelection.collapsed(offset: text.length),
                );
              }
              return _format(after);
            }),
          ],
          prefixIcon: number == null
              ? null
              : ExcludeSemantics(
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      _flag(number.isoCode),
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                ),
        );
      },
    ),
  );
}
