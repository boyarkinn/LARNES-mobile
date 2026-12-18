import 'package:flutter/material.dart';
import 'package:larnes_mobile/features/shell/second_contact.dart';
import 'package:larnes_mobile/core/api/auth_api.dart';
import 'package:larnes_mobile/core/auth/auth_scope.dart';
import 'package:larnes_mobile/core/locale/locale_scope.dart';

String _accountLabel(String code) => switch (code) {
  'ru' => 'Аккаунт',
  'ar' => 'الحساب',
  _ => 'Account',
};

String identityLabel(String code) => switch (code) {
  'ru' => 'Имя для общения',
  'ar' => 'اسم العرض',
  _ => 'Display name',
};

class AccountIdentityButton extends StatelessWidget {
  const AccountIdentityButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.manage_accounts_outlined),
    tooltip: _accountLabel(LocaleScope.of(context).localeCode),
    onPressed: () => openIdentity(context, editLogin: true),
  );
}

Future<bool> openIdentity(
  BuildContext context, {
  bool editLogin = false,
}) async {
  final session = AuthScope.of(context);
  final user = session.user;
  if (user == null) return false;
  final result = await Navigator.of(context).push<AuthUser>(
    MaterialPageRoute(builder: (_) => _IdentityScreen(user, editLogin)),
  );
  if (result == null || session.user?.id != result.id) return false;
  session.applyUser(result);
  return true;
}

class _IdentityScreen extends StatefulWidget {
  const _IdentityScreen(this.user, this.editLogin);
  final AuthUser user;
  final bool editLogin;
  @override
  State<_IdentityScreen> createState() => _IdentityState();
}

class _IdentityState extends State<_IdentityScreen> {
  late final _name = TextEditingController(text: widget.user.chosenName);
  final _password = TextEditingController();
  final _login = TextEditingController();
  late String _locale =
      widget.user.interfaceLocale ?? LocaleScope.of(context).localeCode;
  bool _changingLogin = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    _login.dispose();
    super.dispose();
  }

  Future<void> _save(String failure) async {
    if (_busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final user = await AuthScope.of(context).authApi.updateIdentity({
        'locale': _locale,
        if (_changingLogin) ...{
          'action': 'login',
          'newLogin': _login.text.trim(),
          'currentPassword': _password.text,
        } else ...{
          'action': 'name',
          'displayName': _name.text.trim(),
        },
      });
      if (mounted) Navigator.pop(context, user);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is AuthApiException ? e.message : failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = switch (_locale) {
      'ru' => [
        'Так вас видят другие участники',
        'Сохранить',
        'Изменить логин',
        'Текущий пароль',
        'Новый логин',
        'Не удалось сохранить изменения',
        'Оставьте поле пустым для возврата к имени и фамилии.',
      ],
      'ar' => [
        'سيظهر اسمك للآخرين هكذا',
        'حفظ',
        'تغيير اسم الدخول',
        'كلمة المرور الحالية',
        'اسم الدخول الجديد',
        'تعذر الحفظ',
        'اترك الحقل فارغاً لاستخدام اسمك واسم عائلتك.',
      ],
      _ => [
        'Others will see',
        'Save',
        'Change login',
        'Current password',
        'New login',
        'Could not save changes',
        'Leave blank to use your first and last name.',
      ],
    };
    final user = AuthScope.of(context).user ?? widget.user;
    final fallback = [
      user.firstName,
      user.lastName,
    ].whereType<String>().join(' ').trim();
    final preview = _name.text.trim().isEmpty ? fallback : _name.text.trim();
    return Directionality(
      textDirection: _locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _changingLogin
                ? text[2]
                : widget.editLogin
                ? _accountLabel(_locale)
                : identityLabel(_locale),
          ),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.language),
              onSelected: (v) => setState(() {
                _locale = v;
                _error = null;
              }),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'ru', child: Text('Русский')),
                PopupMenuItem(value: 'en', child: Text('English')),
                PopupMenuItem(value: 'ar', child: Text('العربية')),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (_changingLogin) ...[
                TextField(
                  controller: _password,
                  enabled: !_busy,
                  obscureText: true,
                  decoration: InputDecoration(labelText: text[3]),
                ),
                TextField(
                  controller: _login,
                  enabled: !_busy,
                  maxLength: 32,
                  autocorrect: false,
                  decoration: InputDecoration(labelText: text[4]),
                ),
              ] else ...[
                TextField(
                  controller: _name,
                  enabled: !_busy,
                  maxLength: 80,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: identityLabel(_locale),
                    helperText: text[6],
                    helperMaxLines: 3,
                  ),
                ),
                const SizedBox(height: 16),
                Text(text[0]),
                Text(
                  preview.isEmpty ? '—' : preview,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
              const SizedBox(height: 20),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              FilledButton(
                onPressed: _busy ? null : () => _save(text[5]),
                child: Text(_busy ? '…' : text[1]),
              ),
              if (widget.editLogin &&
                  !_changingLogin &&
                  (user.accountType == 'teacher' ||
                      user.accountType == 'network_owner' ||
                      user.accountType == 'staff')) ...[
                const Divider(),
                if (!user.phoneVerified)
                  SecondContact(
                    key: const ValueKey('sms'),
                    channel: 'sms',
                    locale: _locale,
                    onVerified: () async {
                      if (mounted) setState(() {});
                    },
                  )
                else
                  Text(user.phone ?? '', textDirection: TextDirection.ltr),
                if (!user.emailVerified)
                  SecondContact(
                    key: const ValueKey('email'),
                    channel: 'email',
                    locale: _locale,
                    onVerified: () async {
                      if (mounted) setState(() {});
                    },
                  )
                else
                  Text(user.email ?? '', textDirection: TextDirection.ltr),
              ],
              if (widget.editLogin) ...[
                const Divider(),
                Text(user.login ?? '—'),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _changingLogin = !_changingLogin;
                          _password.clear();
                          _error = null;
                        }),
                  child: Text(
                    _changingLogin ? identityLabel(_locale) : text[2],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
