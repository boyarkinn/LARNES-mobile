import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:larnes_mobile/core/api/api_client.dart';
import 'package:larnes_mobile/core/api/parent_api.dart';
import 'package:larnes_mobile/core/api/parent_panel_error.dart';
import 'package:larnes_mobile/core/auth/lesson_guest_key_storage.dart';
import 'package:larnes_mobile/features/parent/models/lesson_call_pass.dart';
import 'package:larnes_mobile/features/parent/models/lesson_child_board.dart';
import 'package:larnes_mobile/features/parent/models/parent_live_lesson_room.dart';
import 'package:larnes_mobile/features/parent/models/parent_homework.dart';
import 'package:larnes_mobile/l10n/app_localizations.dart';

const lessonGuestKeyHeader = 'X-Larnes-Lesson-Guest-Key';

class LessonInviteGuestApi {
  LessonInviteGuestApi(
    this._client, {
    LessonGuestKeyStorage? storage,
  }) : _storage = storage ?? LessonGuestKeyStorage();

  final ApiClient _client;
  final LessonGuestKeyStorage _storage;

  Future<String?> readStoredKey() => _storage.readKey();

  Future<void> join({
    required String token,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/invite/lesson/guest',
        data: {
          'locale': locale,
          'token': token,
        },
        options: await _guestOptions(),
      );
      final data = _asJsonMap(response.data);
      final guestKey = data?['guestKey'] as String?;
      if (data == null || data['status'] != 'success' || guestKey == null || guestKey.isEmpty) {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentLiveLessonJoinFailed),
        );
      }

      await _storage.writeKey(guestKey);
    } on DioException catch (error) {
      throw _parentApiException(error, l10n, fallback: l10n.parentLiveLessonJoinFailed);
    }
  }

  Future<ParentLiveLessonRoomState?> fetchRoom({
    required String token,
    required String? connectionId,
    String locale = 'ru',
    bool poll = false,
  }) async {
    final key = await _storage.readKey();
    if (key == null || key.isEmpty) {
      return null;
    }

    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/invite/lesson/guest',
        queryParameters: {
          'token': token,
          if (connectionId == null) 'observeOnly': '1',
          if (poll) 'poll': '1',
          if (!poll) 'locale': locale,
        },
        options: await _guestOptions(knownKey: key, connectionId: connectionId),
      );
      if (response.statusCode == 404) {
        return const ParentLiveLessonRoomState(status: 'invalid');
      }

      final data = _asJsonMap(response.data);
      if (data == null) {
        throw ParentApiException(l10n.parentLiveLessonLoadFailed);
      }

      return ParentLiveLessonRoomState.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(error, l10n, fallback: l10n.parentLiveLessonLoadFailed);
    }
  }

  Future<void> leave({
    required String token,
    required String connectionId,
    required String? sessionId,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/invite/lesson/guest/leave',
        data: {'token': token, 'sessionId': ?sessionId},
        options: await _guestOptions(connectionId: connectionId),
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'ok') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentLiveLessonLeaveFailed),
        );
      }
    } on DioException catch (error) {
      throw _parentApiException(error, l10n, fallback: l10n.parentLiveLessonLeaveFailed);
    }
  }

  Future<LessonCallPassOutcome> fetchLessonCallPass({
    required String token,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/invite/lesson/guest/call-pass',
        queryParameters: {
          'locale': locale,
          'token': token,
        },
        options: await _guestOptions(),
      );
      final data = _asJsonMap(response.data);
      if (data == null) {
        throw ParentApiException(l10n.parentLiveLessonCallFailed);
      }
      return LessonCallPassOutcome.fromBody(data);
    } on DioException catch (error) {
      throw _parentApiException(error, l10n, fallback: l10n.parentLiveLessonCallFailed);
    }
  }

  Future<LessonChildBoard?> fetchBoard({required String token, String? link,
    String? ifNoneMatch, void Function(String?)? onETag}) async {
    try {
      final options = await _guestOptions();
      final response = await _client.dio.get(
        '/api/invite/lesson/guest/board',
        queryParameters: {
          'token': token,
          if (link != null && link.isNotEmpty) 'link': link,
        },
        options: options.copyWith(headers: {
          ...?options.headers,
          'If-None-Match': ?ifNoneMatch,
        }, validateStatus: (status) => status != null && status < 500),
      );
      if (response.statusCode == 304) {
        onETag?.call(response.headers.value('etag'));
        return null;
      }
      final board = LessonChildBoard.fromJson(_asJsonMap(response.data));
      onETag?.call(board == null ? null : response.headers.value('etag'));
      return board;
    } on DioException {
      onETag?.call(null);
      return null;
    }
  }

  Future<Map<String, dynamic>?> requestBoard({
    required String token,
    required Map<String, dynamic> body,
  }) async {
    try {
      final response = await _client.dio.post('/api/invite/lesson/guest/board', queryParameters: {'token': token}, data: body, options: await _guestOptions());
      return _asJsonMap(response.data);
    } on DioException catch (error) {
      if (const {'abacus', 'scene', 'presence'}.contains(body['kind']) &&
          error.response?.statusCode == 409) {
        return _asJsonMap(error.response?.data);
      }
      return null;
    }
  }

  Future<bool> sendBoard({
    required String token,
    required Map<String, dynamic> body,
  }) async {
    try {
      final response = await _client.dio.post(
        '/api/invite/lesson/guest/board',
        queryParameters: {'token': token},
        data: body,
        options: await _guestOptions(),
      );
      return _asJsonMap(response.data)?['accepted'] == true;
    } on DioException {
      return false;
    }
  }

  Future<LessonCallTeachers> claimLessonCallRoster({
    required String token,
    required String endpointId,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/invite/lesson/guest/call-roster',
        data: {
          'endpointId': endpointId,
          'locale': locale,
          'token': token,
        },
        options: await _guestOptions(),
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(l10n.parentLiveLessonCallFailed);
      }
      return LessonCallTeachers.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(error, l10n, fallback: l10n.parentLiveLessonCallFailed);
    }
  }

  Future<void> reportLessonTrainerEvent(
    LessonTrainerTelemetryDescriptor descriptor,
    Map<String, dynamic> event,
  ) async {
    await _client.dio.post(
      descriptor.reportUrl,
      data: {
        'events': [event],
        'reportToken': descriptor.reportToken,
        'runId': descriptor.runId,
      },
    );
  }

  Future<Options> _guestOptions({String? knownKey, String? connectionId}) async {
    final key = knownKey ?? await _storage.readKey();
    return Options(
      headers: {
        if (key != null && key.isNotEmpty) lessonGuestKeyHeader: key,
        lessonConnectionHeader: ?connectionId,
      },
    );
  }
}

Map<String, dynamic>? _asJsonMap(dynamic body) {
  if (body is Map<String, dynamic>) {
    return body;
  }
  if (body is Map) {
    return Map<String, dynamic>.from(body);
  }
  return null;
}

String _messageFromBody(dynamic body, AppLocalizations l10n, {String? fallback}) {
  final message = _asJsonMap(body)?['message'];
  if (message is String && message.isNotEmpty) {
    return message;
  }
  return fallback ?? l10n.requestError;
}

ParentApiException _parentApiException(
  DioException error,
  AppLocalizations l10n, {
  required String fallback,
}) {
  final message = error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout
      ? l10n.noConnection
      : _messageFromBody(error.response?.data, l10n, fallback: fallback);
  return ParentApiException(
    message,
    code: parentPanelErrorCode(error.response?.data),
  );
}
