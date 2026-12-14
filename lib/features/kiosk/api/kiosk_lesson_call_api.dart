import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:larnes_mobile/core/api/child_session_api_client.dart';
import 'package:larnes_mobile/core/api/kiosk_api.dart';
import 'package:larnes_mobile/features/parent/models/lesson_call_pass.dart';
import 'package:larnes_mobile/features/parent/models/lesson_child_board.dart';
import 'package:larnes_mobile/features/parent/models/lesson_device_media.dart';
import 'package:larnes_mobile/l10n/app_localizations.dart';

Map<String, dynamic>? _asJsonMap(dynamic body) {
  if (body is Map<String, dynamic>) {
    return body;
  }
  if (body is Map) {
    return Map<String, dynamic>.from(body);
  }
  return null;
}

String? _codeFromBody(dynamic body) {
  final code = _asJsonMap(body)?['code'];
  if (code is String && code.isNotEmpty) {
    return code;
  }
  return null;
}

class KioskLessonCallApi {
  KioskLessonCallApi(this._client);

  final ChildSessionApiClient _client;

  Future<LessonCallPassOutcome> fetchPass({String locale = 'ru', String? assignment}) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/classroom/devices/me/lesson/call-pass',
        queryParameters: {'locale': locale, 'assignment': ?assignment},
      );
      final outcome = LessonCallPassOutcome.fromBody(_asJsonMap(response.data));
      if (!outcome.moving && outcome.pass == null) {
        throw KioskApiException(l10n.requestFailed, code: _codeFromBody(response.data));
      }
      return outcome;
    } on DioException catch (error) {
      throw KioskApiException(
        l10n.requestFailed,
        code: _codeFromBody(error.response?.data),
        statusCode: error.response?.statusCode,
      );
    }
  }

  Future<LessonChildBoard?> fetchBoard({String? link}) async {
    try {
      final response = await _client.dio.get(
        '/api/classroom/devices/me/lesson/board',
        queryParameters: link == null ? null : {'link': link},
      );
      return LessonChildBoard.fromJson(_asJsonMap(response.data));
    } on DioException {
      return null;
    }
  }

  Future<bool> sendBoard(Map<String, dynamic> body) async {
    try {
      final response = await _client.dio.post(
        '/api/classroom/devices/me/lesson/board',
        data: body,
      );
      return _asJsonMap(response.data)?['accepted'] == true;
    } on DioException {
      return false;
    }
  }

  Future<Map<String, dynamic>?> requestBoard(Map<String, dynamic> body) async {
    try {
      final response = await _client.dio.post('/api/classroom/devices/me/lesson/board', data: body);
      return _asJsonMap(response.data);
    } on DioException catch (error) {
      if (const {'abacus', 'scene', 'presence'}.contains(body['kind']) &&
          error.response?.statusCode == 409) {
        return _asJsonMap(error.response?.data);
      }
      return null;
    }
  }

  Future<LessonCallTeachers> claimRoster({
    required String endpointId,
    String locale = 'ru',
    String? assignment,
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/classroom/devices/me/lesson/call-roster',
        data: {'endpointId': endpointId, 'assignment': ?assignment},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw KioskApiException(l10n.requestFailed, code: _codeFromBody(data));
      }
      return LessonCallTeachers.fromJson(data);
    } on DioException catch (error) {
      throw KioskApiException(
        l10n.requestFailed,
        code: _codeFromBody(error.response?.data),
        statusCode: error.response?.statusCode,
      );
    }
  }

  Future<LessonDeviceMedia?> fetchMedia() async {
    final response = await _client.dio.get('/api/classroom/devices/me/lesson/media');
    return LessonDeviceMedia.fromJson(_asJsonMap(response.data)?['media']);
  }

  Future<LessonDeviceMedia?> sendMedia(Map<String, dynamic> body) async {
    final response = await _client.dio.post('/api/classroom/devices/me/lesson/media', data: body);
    return LessonDeviceMedia.fromJson(_asJsonMap(response.data)?['media']);
  }
}
