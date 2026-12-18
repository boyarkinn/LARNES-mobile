import 'package:flutter/material.dart';
import 'package:larnes_mobile/core/auth/auth_scope.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_phone_input.dart';
import 'package:larnes_mobile/features/auth/widgets/otp_input.dart';

enum _Step { view, edit, code }

class SecondContact extends StatefulWidget {
  const SecondContact({
    super.key,
    required this.channel,
    this.locale,
    this.onVerified,
  });

  final String channel;
  final String? locale;
  final Future<void> Function()? onVerified;

  @override
  State<SecondContact> createState() => _SecondContactState();
}

class _SecondContactState extends State<SecondContact> {
  final _draft = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  Map<String, dynamic>? _state;
  var _step = _Step.view;
  var _busy = false;
  bool _failed = false;
  String? _message;

  String get _locale =>
      widget.locale ?? Localizations.localeOf(context).languageCode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _request('read');
    });
  }

  @override
  void dispose() {
    _draft.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  void _show(_Step next) {
    _password.clear();
    _code.clear();
    _draft.text = _state?['contact'] as String? ?? '';
    setState(() {
      _step = next;
      _message = null;
      _failed = false;
    });
  }

  Future<void> _request(String action) async {
    if (_busy) return;
    final session = AuthScope.of(context);
    final owner = session.user?.id;
    if (owner == null) return;
    setState(() {
      _busy = true;
      _failed = false;
      _message = null;
    });
    try {
      final previous = _state?['id'];
      final result = await session.authApi.secondContact({
        'action': action,
        'locale': _locale,
        'channel': widget.channel,
        if (action != 'read') 'pendingId': previous,
        if (action == 'verify') 'code': _code.text,
        if (action == 'edit') ...{
          'contact': _draft.text.trim(),
          'password': _password.text,
        },
      });
      if (!mounted || owner != session.user?.id) return;
      final state = result['state'] as Map<String, dynamic>?;
      if (state == null) {
        final user = await session.authApi.fetchSession();
        if (!mounted || owner != session.user?.id) return;
        if (user == null || user.id != owner) throw StateError('session');
        session.applyUser(user);
        await widget.onVerified?.call();
        return;
      }
      _state = state;
      final message = result['message'] as String?;
      if (message == null || previous != state['id']) {
        _show(
          action != 'read' && state['hasCode'] == true
              ? _Step.code
              : _Step.view,
        );
      }
      setState(() => _message = message);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ru = _locale == 'ru';
    final ar = _locale == 'ar';
    String t(String r, String e, String a) => ru
        ? r
        : ar
        ? a
        : e;
    final sms = widget.channel == 'sms';
    final label = sms
        ? t('Телефон', 'Phone', 'الهاتف')
        : t('Электронная почта', 'Email', 'البريد الإلكتروني');
    final contact = _state?['contact'] as String?;
    final available = _state?['available'] == true;
    final sent = _state?['hasCode'] == true;
    final send = t('Получить код', 'Send code', 'إرسال الرمز');
    Widget button(String label, VoidCallback action) =>
        TextButton(onPressed: _busy ? null : action, child: Text(label));
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleSmall),
            if (_state == null && _failed)
              button(
                t('Повторить', 'Retry', 'إعادة المحاولة'),
                () => _request('read'),
              ),
            if (_step == _Step.edit) ...[
              if (sms)
                AuthPhoneInput(controller: _draft, busy: _busy)
              else
                TextField(
                  controller: _draft,
                  enabled: !_busy,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  autofillHints: const [AutofillHints.email],
                  decoration: InputDecoration(labelText: label),
                ),
              TextField(
                controller: _password,
                enabled: !_busy,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(
                  labelText: t(
                    'Текущий пароль',
                    'Current password',
                    'كلمة المرور الحالية',
                  ),
                ),
              ),
              Wrap(
                children: [
                  button(
                    available ? send : t('Сохранить', 'Save', 'حفظ'),
                    () => _request('edit'),
                  ),
                  button(
                    t('Отмена', 'Cancel', 'إلغاء'),
                    () => _show(_Step.view),
                  ),
                ],
              ),
            ] else if (contact != null) ...[
              SelectableText(contact, textDirection: TextDirection.ltr),
              Text(
                available
                    ? t(
                        'Подтвердите для входа и восстановления доступа.',
                        'Verify to sign in and recover your account.',
                        'أكّد جهة الاتصال لتسجيل الدخول واستعادة الحساب.',
                      )
                    : t(
                        'SMS недоступны. Можно указать другой номер.',
                        'SMS is unavailable. Try another number.',
                        'الرسائل النصية غير متاحة. جرّب رقماً آخر.',
                      ),
              ),
              if (_step == _Step.code) ...[
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: OtpInput(controller: _code),
                ),
                Wrap(
                  children: [
                    ValueListenableBuilder(
                      valueListenable: _code,
                      builder: (_, value, _) => FilledButton(
                        onPressed: !_busy && value.text.length == 6
                            ? () => _request('verify')
                            : null,
                        child: Text(t('Подтвердить', 'Verify', 'تأكيد')),
                      ),
                    ),
                    if (available)
                      button(
                        t('Отправить ещё раз', 'Resend', 'إعادة الإرسال'),
                        () => _request('send'),
                      ),
                    button(
                      t('Позже', 'Later', 'لاحقاً'),
                      () => _show(_Step.view),
                    ),
                  ],
                ),
              ] else
                Wrap(
                  children: [
                    if (sent)
                      button(
                        t('Ввести код', 'Enter code', 'إدخال الرمز'),
                        () => _show(_Step.code),
                      )
                    else if (available)
                      button(send, () => _request('send')),
                    button(
                      t('Исправить', 'Edit', 'تعديل'),
                      () => _show(_Step.edit),
                    ),
                    button(
                      t(
                        'Убрать контакт',
                        'Remove contact',
                        'إزالة جهة الاتصال',
                      ),
                      () => _request('remove'),
                    ),
                  ],
                ),
            ] else if (_state != null)
              button(t('Добавить', 'Add', 'إضافة'), () => _show(_Step.edit)),
            if (_busy) const LinearProgressIndicator(),
            if (_message != null || _failed)
              Text(
                _message ??
                    t(
                      'Проверьте данные и повторите попытку.',
                      'Check your details and try again.',
                      'تحقق من البيانات وحاول مرة أخرى.',
                    ),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    );
  }
}
