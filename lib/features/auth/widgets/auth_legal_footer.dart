import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:larnes_mobile/core/navigation/legal_web_url.dart';
import 'package:larnes_mobile/core/navigation/public_site.dart';
import 'package:larnes_mobile/core/navigation/open_external_url.dart';
import 'package:larnes_mobile/features/auth/theme/auth_theme.dart';
import 'package:larnes_mobile/l10n/l10n_extensions.dart';

class AuthLegalFooter extends StatelessWidget {
  const AuthLegalFooter({super.key});

  Future<void> _openLegal(BuildContext context) async {
    final locale = Localizations.localeOf(context).languageCode;
    final base = await currentPublicSite();
    if (context.mounted) {
      await openExternalUrlString(buildLegalHubUrl(locale: locale, base: base));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Center(
        child: Semantics(
          button: true,
          label: context.l10n.authLegalLink,
          child: GestureDetector(
            onTap: () => _openLegal(context),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text(
                context.l10n.authLegalLink,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AuthColors.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
