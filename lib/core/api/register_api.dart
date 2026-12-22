import 'package:larnes_mobile/l10n/registration_ar.dart';
import 'package:dio/dio.dart';
import 'package:larnes_mobile/core/api/api_client.dart';
import 'package:larnes_mobile/core/api/api_error_body.dart';
import 'package:larnes_mobile/core/api/auth_api.dart';
import 'package:larnes_mobile/core/config/mobile_config.dart';
import 'package:larnes_mobile/features/auth/models/register_flow.dart';
import 'package:larnes_mobile/l10n/app_localizations.dart';

Map<String, dynamic>? _asJsonMap(dynamic body) => parseApiJsonBody(body);

String _messageFromBody(
  dynamic body,
  AppLocalizations l10n, {
  String? fallback,
}) => apiMessageFromBody(body, l10n, fallback: fallback);

class RegisterApi {
  RegisterApi(this._client);

  final ApiClient _client;
  final _configs = <String, MobileConfig>{};

  Future<MobileConfig> fetchConfig({
    bool forceRefresh = false,
    String locale = 'ru',
  }) async {
    if (_configs[locale] != null && !forceRefresh) {
      return _configs[locale]!;
    }

    try {
      final response = await _client.dio.get(
        '/api/mobile/config',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data != null && data['status'] == 'success') {
        _configs[locale] = MobileConfig.fromJson(data);
        return _configs[locale]!;
      }
    } on DioException {
      // Fallback for offline dev.
    }

    return _configs[locale] ?? MobileConfig.fallback;
  }

  Future<RegisterFlowData> sendOtp({
    required RegisterFlowData flow,
    String locale = 'ru',
  }) async {
    final l10n = registrationMessages(locale);
    try {
      final response = await _client.dio.post(
        '/api/mobile/auth/register/send-otp',
        data: {...flow.registrationContact, 'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw RegisterApiException(_messageFromBody(data, l10n));
      }
      final normalized = data['contact'] as String?;
      if (normalized == null || normalized.isEmpty) {
        throw RegisterApiException(l10n.sendCodeFailed);
      }
      if (data['registrationVersion'] != 2 ||
          data['phone'] is! String ||
          (data['email'] != null && data['email'] is! String) ||
          !['sms', 'email'].contains(data['channel']) ||
          normalized != data[data['channel'] == 'email' ? 'email' : 'phone']) {
        throw RegisterApiException(l10n.sendCodeFailed);
      }
      return RegisterFlowData(
        accountType: flow.accountType,
        redirectPath: flow.redirectPath,
        phone: data['phone'] as String,
        email: data['email'] as String? ?? '',
        contact: normalized,
        channel: data['channel'] == 'email'
            ? RegisterContactChannel.email
            : RegisterContactChannel.sms,
      );
    } on DioException catch (error) {
      throw RegisterApiException(
        _messageFromBody(
          error.response?.data,
          l10n,
          fallback: apiNetworkMessage(error, l10n),
        ),
      );
    }
  }

  Future<String> verifyOtp({
    required RegisterFlowData flow,
    required String code,
    String locale = 'ru',
  }) async {
    final l10n = registrationMessages(locale);
    try {
      final response = await _client.dio.post(
        '/api/mobile/auth/register/verify-otp',
        data: {...flow.registrationContact, 'code': code, 'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw RegisterApiException(_messageFromBody(data, l10n));
      }
      final token = data['verificationToken'] as String?;
      if (token == null || token.isEmpty) {
        throw RegisterApiException(l10n.verifyContactFailed);
      }
      return token;
    } on DioException catch (error) {
      throw RegisterApiException(
        _messageFromBody(
          error.response?.data,
          l10n,
          fallback: apiNetworkMessage(error, l10n),
        ),
      );
    }
  }

  Future<void> resendOtp({
    required RegisterFlowData flow,
    String locale = 'ru',
  }) async {
    final l10n = registrationMessages(locale);
    try {
      final response = await _client.dio.post(
        '/api/mobile/auth/register/resend-otp',
        data: {...flow.registrationContact, 'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw RegisterApiException(_messageFromBody(data, l10n));
      }
    } on DioException catch (error) {
      throw RegisterApiException(
        _messageFromBody(
          error.response?.data,
          l10n,
          fallback: apiNetworkMessage(error, l10n),
        ),
      );
    }
  }

  Future<LoginResult> register({
    required RegisterFlowData flow,
    required String verificationToken,
    required Map<String, dynamic> profile,
    required String idempotencyKey,
    required String termsVersionId,
    String locale = 'ru',
  }) async {
    final l10n = registrationMessages(locale);
    try {
      final response = await _client.dio.post(
        '/api/mobile/auth/register',
        data: {
          ...flow.registrationContact,
          'locale': locale,
          'idempotencyKey': idempotencyKey,
          'termsAccepted': true,
          'termsVersionId': termsVersionId,
          'verificationToken': verificationToken,
          ...profile,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw RegisterApiException(_messageFromBody(data, l10n));
      }
      final token = data['token'] as String?;
      if (token == null || token.isEmpty) {
        throw RegisterApiException(l10n.createAccountFailed);
      }
      await _client.tokenStorage.writeToken(token);
      return LoginResult(
        token: token,
        accountType: data['accountType'] as String,
        homePath: data['homePath'] as String? ?? '/parent',
        user: AuthUser.fromJson(data['user'] as Map<String, dynamic>),
      );
    } on DioException catch (error) {
      throw RegisterApiException(
        _messageFromBody(
          error.response?.data,
          l10n,
          fallback: apiNetworkMessage(error, l10n),
        ),
      );
    }
  }
}

class RegisterApiException implements Exception {
  const RegisterApiException(this.message);
  final String message;

  @override
  String toString() => message;
}
