import '../config/app_config.dart';

String buildLegalHubUrl({
  required String locale,
  String base = AppConfig.publicBaseUrl,
}) {
  final language = locale == 'en' || locale == 'ar' ? locale : 'ru';
  return buildAppWebUrl('/$language/legal', base: base);
}

String buildAppWebUrl(String path, {String base = AppConfig.publicBaseUrl}) {
  final origin = base.replaceFirst(RegExp(r'/$'), '');
  final normalizedPath = path.startsWith('/') ? path : '/$path';
  return '$origin$normalizedPath';
}
