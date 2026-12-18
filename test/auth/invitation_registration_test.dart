import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/core/routing/home_path_mapper.dart';
import 'package:larnes_mobile/features/auth/models/register_flow.dart';

void main() {
  for (final kind in ['family-guardian', 'family-join-request', 'lesson']) {
    test('$kind keeps the exact invitation and skips role selection', () {
      final from = '/invite/$kind?token=abc%2B123';
      final path = Uri.parse(registrationPath(from));
      expect(path.path, '/register/parent/contact');
      expect(path.queryParameters['from'], from);
      final flow = RegisterFlowData(
        accountType: RegisterAccountType.parent,
        redirectPath: path.queryParameters['from'],
      ).copyWith(verificationToken: 'proof');
      expect(
        flow.registrationContact['familyGuardianInviteToken'],
        kind == 'family-guardian' ? 'abc+123' : null,
      );
      expect(
        resolvePostAuthDestination(
          accountType: 'parent',
          homePath: '/parent',
          familySetupComplete: true,
          redirectPath: flow.redirectPath,
        ),
        from,
      );
      final next = resolvePostAuthDestination(
        accountType: 'parent',
        homePath: '/parent',
        familySetupComplete: false,
        redirectPath: flow.redirectPath,
      );
      if (kind == 'family-guardian') {
        expect(next, from);
      } else {
        expect(Uri.parse(next).queryParameters['from'], from);
      }
    });
  }
  test('unknown paths never select a role or an external destination', () {
    for (final input in [
      '//host/invite/lesson?token=abc',
      '/invite/lesson/../guardian',
      'https://example.test',
    ]) {
      expect(registrationPath(input), '/register');
    }
  });
}
