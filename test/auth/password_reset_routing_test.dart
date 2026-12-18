import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/core/api/api_client.dart';
import 'package:larnes_mobile/core/api/password_reset_api.dart';
import 'package:larnes_mobile/features/auth/widgets/auth_phone_input.dart';
import 'package:larnes_mobile/core/routing/home_path_mapper.dart';

void main() {
  test('changing the country preserves the national number', () {
    const countries = [(name: 'RU', prefix: '+7'), (name: 'GB', prefix: '+44')];
    expect(replaceCountryCode('9990004001', '+7', countries), '+79990004001');
    expect(replaceCountryCode('+44 1234', '+7', countries), '+7 1234');
    expect(
      replaceCountryCode('+79990004001', '+44', countries),
      '+449990004001',
    );
  });
  test('expired password proof is recoverable in Arabic', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          expect(options.data['locale'], 'ar');
          handler.reject(
            DioException(
              requestOptions: options,
              response: Response(
                requestOptions: options,
                statusCode: 400,
                data: {
                  'status': 'error',
                  'verificationExpired': true,
                  'message': 'انتهت صلاحية الجلسة.',
                },
              ),
            ),
          );
        },
      ),
    );
    final api = PasswordResetApi(ApiClient(dio: dio));
    await expectLater(
      api.setPassword(
        verificationToken: 'expired',
        password: 'test',
        confirmPassword: 'test',
        locale: 'ar',
      ),
      throwsA(
        isA<PasswordResetApiException>().having(
          (e) => e.verificationExpired,
          'expired',
          true,
        ),
      ),
    );
  });

  group('isAuthRoute', () {
    test('includes password reset routes for guest access', () {
      expect(isAuthRoute('/login'), isTrue);
      expect(isAuthRoute('/register'), isTrue);
      expect(isAuthRoute('/password-reset'), isTrue);
      expect(isAuthRoute('/password-reset/otp'), isTrue);
      expect(isAuthRoute('/password-reset/password'), isTrue);
      expect(isAuthRoute('/parent'), isFalse);
    });
  });
}
