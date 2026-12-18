import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:larnes_mobile/core/auth/auth_scope.dart';
import 'package:larnes_mobile/features/shell/account_identity.dart';

class ContactReminder extends StatefulWidget {
  const ContactReminder({super.key});
  @override
  State<ContactReminder> createState() => _ContactReminderState();
}

class _ContactReminderState extends State<ContactReminder> {
  bool _hidden = false;
  @override
  Widget build(BuildContext context) {
    if (_hidden) return const SizedBox.shrink();
    final session = AuthScope.of(context);
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final user = session.user;
        if (user == null ||
            user.phoneVerified && user.emailVerified ||
            !const [
              'teacher',
              'parent',
              'network_owner',
              'staff',
              'admin',
            ].contains(user.accountType)) {
          return const SizedBox.shrink();
        }
        final first = !user.phoneVerified && !user.emailVerified;
        final (message, open, later) = switch (Localizations.localeOf(
          context,
        ).languageCode) {
          'ru' => (
            first
                ? 'Добавьте телефон или почту, чтобы можно было восстановить доступ.'
                : 'Подтвердите второй контакт для восстановления доступа.',
            'К настройкам',
            'Позже',
          ),
          'ar' => (
            first
                ? 'أضف رقم هاتف أو بريدًا إلكترونيًا لاستعادة حسابك.'
                : 'أكّد جهة اتصال ثانية لاستعادة حسابك.',
            'إعدادات الحساب',
            'لاحقاً',
          ),
          _ => (
            first
                ? 'Add a phone number or email address for account recovery.'
                : 'Verify a second contact for account recovery.',
            'Account settings',
            'Later',
          ),
        };
        return Material(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 8, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message),
                Wrap(
                  children: [
                    TextButton(
                      onPressed: () {
                        if (user.accountType == 'parent' ||
                            user.accountType == 'admin') {
                          context.go('/${user.accountType}/account');
                        } else {
                          openIdentity(context, editLogin: true);
                        }
                      },
                      child: Text(open),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _hidden = true),
                      child: Text(later),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
