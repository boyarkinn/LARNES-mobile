import 'package:dio/dio.dart';
import 'package:larnes_mobile/l10n/registration_ar.dart';
import 'package:larnes_mobile/l10n/app_localizations.dart';
import 'package:larnes_mobile/core/api/api_client.dart';
import 'package:larnes_mobile/core/api/api_error_body.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.accountType,
    this.email,
    this.chosenName,
    this.firstName,
    this.lastName,
    this.phone,
    this.patronymic,
    this.city,
    this.dateOfBirth,
    this.login,
    this.timeZone,
    this.cityTimeZone,
    this.interfaceLocale,
    this.phoneVerified = false,
    this.emailVerified = false,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as String,
      accountType: json['accountType'] as String,
      email: json['email'] as String?,
      chosenName: json['displayName'] as String?,
      firstName: json['firstName'] as String?,
      lastName: json['lastName'] as String?,
      phone: json['phone'] as String?,
      patronymic: json['patronymic'] as String?,
      city: json['city'] as String?,
      dateOfBirth: json['dateOfBirth'] as String?,
      login: json['login'] as String?,
      timeZone: json['timeZone'] as String?,
      cityTimeZone: json['cityTimeZone'] as String?,
      interfaceLocale: json['interfaceLocale'] as String?,
      phoneVerified: json['phoneVerifiedAt'] != null,
      emailVerified: json['emailVerifiedAt'] != null,
    );
  }

  final String id;
  final String accountType;
  final String? email;
  final String? chosenName;
  final String? firstName;
  final String? lastName;
  final String? phone;
  final String? patronymic;
  final String? city;
  final String? dateOfBirth;
  final String? login;
  final String? timeZone;
  final String? cityTimeZone;
  final String? interfaceLocale;
  final bool phoneVerified;
  final bool emailVerified;

  String get displayName {
    final name = chosenName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final parts = [
      firstName,
      lastName,
    ].whereType<String>().where((s) => s.isNotEmpty);
    if (parts.isNotEmpty) {
      return parts.join(' ');
    }
    return '—';
  }

  String get fullName {
    final parts = [
      lastName,
      firstName,
      patronymic,
    ].whereType<String>().where((part) => part.isNotEmpty);
    if (parts.isNotEmpty) {
      return parts.join(' ');
    }
    return displayName;
  }
}

sealed class LoginOutcome {
  const LoginOutcome();
}

class UserLoginOutcome extends LoginOutcome {
  const UserLoginOutcome({
    required this.token,
    required this.accountType,
    required this.homePath,
    required this.user,
  });

  final String token;
  final String accountType;
  final String homePath;
  final AuthUser user;
}

class DeviceEnrollmentLoginOutcome extends LoginOutcome {
  const DeviceEnrollmentLoginOutcome({
    required this.deviceToken,
    required this.deviceId,
    required this.deviceKind,
    required this.expiresAt,
  });

  final String deviceToken;
  final String deviceId;
  final String deviceKind;
  final String expiresAt;
}

typedef LoginResult = UserLoginOutcome;

typedef PhoneCountry = ({String name, String prefix});

class AuthApi {
  AuthApi(this._client);

  final ApiClient _client;

  Future<List<PhoneCountry>> phoneCountries(String locale) async {
    final response = await _client.dio.get(
      '/api/mobile/auth/phone-countries',
      queryParameters: {'locale': locale},
    );
    final rows = response.data['countries'] as List;
    return [
      for (final row in rows)
        (name: row['name'] as String, prefix: row['prefix'] as String),
    ];
  }

  Future<LoginOutcome> login({
    required String login,
    required String password,
    String locale = 'ru',
    bool rememberMe = false,
  }) async {
    final l10n = registrationMessages(locale);
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/api/mobile/auth/login',
        data: {
          'login': login,
          'password': password,
          'locale': locale,
          'rememberMe': rememberMe,
        },
      );
      final data = response.data;
      if (data == null || data['status'] != 'success') {
        throw AuthApiException(_messageFromBody(data, l10n));
      }

      if (data['kind'] == 'device_enrollment') {
        final deviceToken = data['deviceToken'] as String?;
        if (deviceToken == null || deviceToken.isEmpty) {
          throw AuthApiException(l10n.tokenFetchFailed);
        }

        return DeviceEnrollmentLoginOutcome(
          deviceToken: deviceToken,
          deviceId: data['deviceId'] as String,
          deviceKind: data['deviceKind'] as String,
          expiresAt: data['expiresAt'] as String,
        );
      }

      final token = data['token'] as String?;
      if (token == null || token.isEmpty) {
        throw AuthApiException(l10n.tokenFetchFailed);
      }
      await _client.tokenStorage.writeToken(token);
      return UserLoginOutcome(
        token: token,
        accountType: data['accountType'] as String,
        homePath: data['homePath'] as String? ?? '/parent',
        user: AuthUser.fromJson(data['user'] as Map<String, dynamic>),
      );
    } on DioException catch (error) {
      throw AuthApiException(
        apiMessageFromBody(
          error.response?.data,
          l10n,
          fallback: apiNetworkMessage(error, l10n),
        ),
      );
    }
  }

  Future<AuthUser?> fetchSession() async {
    try {
      final response = await _client.dio.get<Map<String, dynamic>>(
        '/api/mobile/auth/session',
      );
      final data = response.data;
      if (data == null || data['status'] != 'success') {
        return null;
      }
      return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await _client.tokenStorage.clearToken();
        return null;
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> secondContact(Map<String, dynamic> input) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/mobile/account/second-contact',
      data: input,
    );
    return response.data!;
  }

  Future<AuthUser> updateIdentity(Map<String, String> input) async {
    try {
      final response = await _client.dio.patch<Map<String, dynamic>>(
        '/api/mobile/account/identity',
        data: input,
      );
      return AuthUser.fromJson(response.data!['user'] as Map<String, dynamic>);
    } on DioException catch (error) {
      final data = error.response?.data;
      if (data is Map && data['message'] is String) {
        throw AuthApiException(data['message'] as String);
      }
      rethrow;
    }
  }

  Future<void> saveInterfaceLocale(String locale) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/api/account/interface-locale',
      data: {'locale': locale},
    );
    if (response.statusCode != 200) {
      throw AuthApiException('interface locale');
    }
  }

  Future<void> logout() => _client.tokenStorage.clearToken();

  static String _messageFromBody(
    Map<String, dynamic>? body,
    AppLocalizations l10n,
  ) => apiMessageFromBody(body, l10n);
}

class AuthApiException implements Exception {
  const AuthApiException(this.message);
  final String message;

  @override
  String toString() => message;
}
