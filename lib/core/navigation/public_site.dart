import 'package:dio/dio.dart';
import '../config/app_config.dart';
import '../config/release_domains.dart';

/// Only the published website may move. The API never comes from a link or
/// this response. Send neither account credentials nor the destination path.
Future<String> currentPublicSite({Dio? client}) async {
  const override = String.fromEnvironment('PUBLIC_SITE_URL');
  if (override.isNotEmpty) return override;
  final http =
      client ?? Dio(BaseOptions(connectTimeout: const Duration(seconds: 3)));
  try {
    final response = await http.getUri<Object?>(
      Uri.parse(AppConfig.apiBaseUrl).resolve('/api/public-origin'),
      options: Options(
        followRedirects: false,
        receiveTimeout: const Duration(seconds: 3),
      ),
    );
    final data = response.data;
    final value = data is Map ? data['origin'] : null;
    if (response.statusCode == 200 &&
        value is String &&
        ReleaseDomains.pollHosts.any((host) => value == 'https://$host')) {
      return value;
    }
  } on DioException {
    // The signed release has a known working website even during maintenance.
  } finally {
    if (client == null) http.close(force: true);
  }
  return AppConfig.publicBaseUrl;
}
