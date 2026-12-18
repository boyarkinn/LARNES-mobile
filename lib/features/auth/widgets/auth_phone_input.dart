import 'package:flutter/material.dart';
import 'package:larnes_mobile/core/api/auth_api.dart';
import 'package:larnes_mobile/core/auth/auth_scope.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_text_field.dart';
import 'package:larnes_mobile/l10n/l10n_extensions.dart';

/// Keep the complete number editable for paste and autofill, even offline.
class AuthPhoneInput extends StatefulWidget {
  const AuthPhoneInput({
    super.key,
    required this.controller,
    required this.busy,
    this.onDone,
  });
  final TextEditingController controller;
  final bool busy;
  final VoidCallback? onDone;

  @override
  State<AuthPhoneInput> createState() => _AuthPhoneInputState();
}

class _AuthPhoneInputState extends State<AuthPhoneInput> {
  Future<void> _choose() async {
    final labels = context.l10n;
    final locale = Localizations.localeOf(context).languageCode;
    final result = AuthScope.of(
      context,
    ).authApi.phoneCountries(locale).catchError((Object _) => <PhoneCountry>[]);
    var query = '';
    final picked =
        await showModalBottomSheet<
          ({String prefix, List<PhoneCountry> countries})
        >(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (sheet) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(sheet).bottom,
              ),
              child: FractionallySizedBox(
                heightFactor: .85,
                child: StatefulBuilder(
                  builder: (context, refresh) => Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: TextField(
                          decoration: InputDecoration(
                            labelText: labels.countrySearch,
                            prefixIcon: const Icon(Icons.search),
                          ),
                          onChanged: (value) =>
                              refresh(() => query = value.trim().toLowerCase()),
                        ),
                      ),
                      Expanded(
                        child: FutureBuilder<List<PhoneCountry>>(
                          future: result,
                          builder: (context, snapshot) {
                            if (snapshot.hasError ||
                                snapshot.data?.isEmpty == true) {
                              return Center(child: Text(labels.requestFailed));
                            }
                            if (!snapshot.hasData) {
                              return const Center(
                                child: CircularProgressIndicator(),
                              );
                            }
                            final items = snapshot.data!
                                .where(
                                  (item) =>
                                      item.name.toLowerCase().contains(query) ||
                                      item.prefix.contains(query),
                                )
                                .toList();
                            return ListView.builder(
                              itemCount: items.length,
                              itemBuilder: (context, index) {
                                final item = items[index];
                                return ListTile(
                                  title: Text(item.name),
                                  trailing: Text(
                                    item.prefix,
                                    textDirection: TextDirection.ltr,
                                  ),
                                  onTap: () => Navigator.pop(context, (
                                    prefix: item.prefix,
                                    countries: snapshot.data!,
                                  )),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
    if (!mounted || picked == null || widget.busy) return;
    final controller = widget.controller;
    final value = replaceCountryCode(
      controller.text,
      picked.prefix,
      picked.countries,
    );
    controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  @override
  Widget build(BuildContext context) => AuthInput(
    controller: widget.controller,
    label: context.l10n.registrationPhoneLabel,
    readOnly: widget.busy,
    autofillHints: const [AutofillHints.telephoneNumber],
    keyboardType: TextInputType.phone,
    prefixIcon: IconButton(
      tooltip: context.l10n.countrySearch,
      icon: const Icon(Icons.public, size: 20),
      onPressed: widget.busy ? null : _choose,
    ),
    textInputAction: widget.onDone == null
        ? TextInputAction.next
        : TextInputAction.done,
    onSubmitted: (_) {
      if (!widget.busy) widget.onDone?.call();
    },
  );
}

String replaceCountryCode(
  String number,
  String prefix,
  List<PhoneCountry> countries,
) {
  final value = number.trim();
  if (!value.startsWith('+')) return prefix + value;
  final current = countries
      .where((item) => value.startsWith(item.prefix))
      .firstOrNull;
  if (current == null) return value == '+' ? prefix : value;
  return prefix + value.substring(current.prefix.length);
}
