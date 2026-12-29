import 'package:larnes_mobile/core/config/release_domains.dart';

enum ExternalProvider { yandex, google }

/// Injected only by a verified personal build. Its transport must attest the
/// exact POST body and omit cookies and bearer tokens. There is no web fallback.
class ExternalLogin {
  const ExternalLogin({required this.postAttested, required this.start});

  final Future<Object?> Function(Uri endpoint, String body) postAttested;
  final Future<void> Function(ExternalProvider provider, String locale) start;

  Future<ExternalProvider?> option() async {
    final endpoint = Uri.parse(
      ReleaseDomains.mobileApi,
    ).resolve('/api/mobile/auth/external/v1/options');
    try {
      final response = await postAttested(endpoint, '{}');
      // Each current native release supports a single method. Reject mixed,
      // unknown and stale response formats without guessing from the locale.
      return switch (response) {
        {'status': 'success', 'providers': ['yandex']} =>
          ExternalProvider.yandex,
        {'status': 'success', 'providers': ['google']} =>
          ExternalProvider.google,
        _ => null,
      };
    } catch (_) {
      return null;
    }
  }
}
