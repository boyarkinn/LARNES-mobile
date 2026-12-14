import 'package:dio/dio.dart';
import 'package:larnes_mobile/core/api/native_homework_api.dart';
import 'package:larnes_mobile/core/api/topic_chain_runs_api.dart';
import 'package:flutter/material.dart';
import 'package:larnes_mobile/core/api/api_client.dart';
import 'package:larnes_mobile/core/api/parent_panel_error.dart';
import 'package:larnes_mobile/core/auth/lesson_guest_key_storage.dart';
import 'package:larnes_mobile/features/parent/models/child_classroom_qr.dart';
import 'package:larnes_mobile/features/parent/models/lesson_call_pass.dart';
import 'package:larnes_mobile/features/parent/models/lesson_child_board.dart';
import 'package:larnes_mobile/features/parent/models/parent_child.dart';
import 'package:larnes_mobile/features/parent/models/parent_homework.dart';
import 'package:larnes_mobile/features/parent/models/parent_lesson_invite.dart';
import 'package:larnes_mobile/features/parent/models/parent_live_lesson_room.dart';
import 'package:larnes_mobile/features/parent/models/parent_program.dart';
import 'package:larnes_mobile/features/parent/models/parent_activity.dart';
import 'package:larnes_mobile/features/parent/models/parent_reward.dart';
import 'package:larnes_mobile/features/parent/models/parent_trainer_catalog.dart';
import 'package:larnes_mobile/features/admin/models/trainer_play.dart';
import 'package:larnes_mobile/l10n/app_localizations.dart';

const lessonConnectionHeader = 'X-Larnes-Lesson-Connection';

Map<String, dynamic>? _asJsonMap(dynamic body) => parentPanelErrorMap(body);

String _messageFromBody(
  dynamic body,
  AppLocalizations l10n, {
  String? fallback,
}) =>
    parentPanelErrorMessage(body, l10n, fallback: fallback);

ParentApiException _parentApiException(
  dynamic body,
  AppLocalizations l10n, {
  String? fallback,
}) =>
    ParentApiException(
      _messageFromBody(body, l10n, fallback: fallback),
      code: parentPanelErrorCode(body),
    );

class ChildProfileLegalSubmission {
  const ChildProfileLegalSubmission({
    required this.authorityBasis,
    required this.childId,
    required this.documentVersionId,
    required this.idempotencyKey,
  });

  final String authorityBasis;
  final String childId;
  final String documentVersionId;
  final String idempotencyKey;

  Map<String, dynamic> toJson() => {
        'authorityBasis': authorityBasis,
        'authorityDeclared': true,
        'childId': childId,
        'consentAccepted': true,
        'documentVersionId': documentVersionId,
        'idempotencyKey': idempotencyKey,
      };
}

class DsarReceipt {
  const DsarReceipt({required this.dueAt, required this.requestNumber});

  final DateTime dueAt;
  final String requestNumber;
}

class SafetyCaseReceipt {
  const SafetyCaseReceipt({required this.caseNumber, required this.dueAt});

  final String caseNumber;
  final DateTime dueAt;
}

class SafetyCaseSummary {
  const SafetyCaseSummary({
    required this.caseNumber,
    required this.receivedAt,
    required this.status,
  });

  final String caseNumber;
  final DateTime receivedAt;
  final String status;
}

class ParentApi {
  NativeHomeworkApi get nativeHomework => NativeHomeworkApi(_client.dio);
  TopicChainRunsApi get topicChainRuns => TopicChainRunsApi(_client.dio);
  ParentApi(this._client);

  final ApiClient _client;

  /// Technical diagnostics use the same adult Bearer as the homework itself.
  Future<int> reportTrainerRuntimeError(Map<String, Object?> event) async {
    try {
      final response = await _client.dio.post(
        '/api/mobile/trainers/runtime-errors',
        data: event,
      );
      return response.statusCode ?? 0;
    } on DioException catch (error) {
      return error.response?.statusCode ?? 0;
    }
  }

  Future<List<ParentChild>> listChildren({String locale = 'ru'}) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(_messageFromBody(data, l10n, fallback: l10n.parentLoadChildrenFailed));
      }
      final children = data['children'] as List<dynamic>? ?? const [];
      return children
          .map(
            (item) => ParentChild.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<void> joinLiveLesson({
    required String childId,
    required String sessionId,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/mobile/parent/children/$childId/live-lesson/join',
        data: {
          'locale': locale,
          'sessionId': sessionId,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentLiveLessonJoinFailed),
        );
      }
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<String> peekLessonInvite({
    required String token,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/invite/lesson',
        queryParameters: {'token': token},
      );
      final data = _asJsonMap(response.data);
      final status = data?['status'] as String?;
      if (status == 'active' || status == 'expired' || status == 'invalid') {
        return status!;
      }

      throw ParentApiException(
        _messageFromBody(data, l10n, fallback: l10n.inviteInvalid),
      );
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentLessonInvite> fetchLessonInvite({
    required String token,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/lesson-invite',
        queryParameters: {'locale': locale, 'token': token},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.inviteInvalid),
        );
      }

      return ParentLessonInvite.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<void> joinLessonInvite({
    required String childId,
    required String token,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final guestKey = await LessonGuestKeyStorage().readKey();
      final response = await _client.dio.post(
        '/api/mobile/parent/lesson-invite/join',
        data: {
          'childId': childId,
          'locale': locale,
          'token': token,
          if (guestKey != null && guestKey.isNotEmpty) 'guestKey': guestKey,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentLiveLessonJoinFailed),
        );
      }
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentLiveLessonRoomState> fetchLiveLessonRoom({
    required String childId,
    required String connectionId,
    String? sessionId,
    String locale = 'ru',
    bool poll = false,
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/live-lesson',
        options: Options(headers: {lessonConnectionHeader: connectionId}),
        queryParameters: {
          'locale': locale,
          if (poll) 'poll': '1',
          'sessionId': ?sessionId,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null) {
        throw ParentApiException(l10n.parentLiveLessonLoadFailed);
      }

      final room = ParentLiveLessonRoomState.fromJson(data);
      if (!room.isOk && !room.isGone) {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentLiveLessonLoadFailed),
        );
      }

      return room;
    } on DioException catch (error) {
      final statusCode = error.response?.statusCode;
      if (statusCode == 401 || statusCode == 403 || statusCode == 404) {
        throw ParentApiException(
          _messageFromBody(
            error.response?.data,
            l10n,
            fallback: l10n.parentLiveLessonLoadFailed,
          ),
          code: 'gone',
        );
      }

      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<LessonCallPassOutcome> fetchLessonCallPass({
    required String childId,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/live-lesson/call-pass',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null) {
        throw ParentApiException(l10n.parentLiveLessonCallFailed);
      }

      return LessonCallPassOutcome.fromBody(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: l10n.parentLiveLessonCallFailed,
      );
    }
  }

  Future<LessonChildBoard?> fetchChildBoard({
    required String childId,
    String? link,
    String? ifNoneMatch,
    void Function(String?)? onETag,
  }) async {
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/live-lesson/board',
        queryParameters: link == null || link.isEmpty ? null : {'link': link},
        options: Options(headers: {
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

  Future<Map<String, dynamic>?> requestChildBoard({
    required String childId,
    required Map<String, dynamic> body,
  }) async {
    try {
      final response = await _client.dio.post('/api/mobile/parent/children/$childId/live-lesson/board', data: body);
      return _asJsonMap(response.data);
    } on DioException catch (error) {
      if (const {'abacus', 'scene', 'presence'}.contains(body['kind']) &&
          error.response?.statusCode == 409) {
        return _asJsonMap(error.response?.data);
      }
      return null;
    }
  }

  Future<bool> sendChildBoard({
    required String childId,
    required Map<String, dynamic> body,
  }) async {
    try {
      final response = await _client.dio.post(
        '/api/mobile/parent/children/$childId/live-lesson/board',
        data: body,
      );
      final data = _asJsonMap(response.data);
      return data?['accepted'] == true;
    } on DioException {
      return false;
    }
  }

  Future<LessonCallTeachers> claimLessonCallRoster({
    required String childId,
    required String endpointId,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/mobile/parent/children/$childId/live-lesson/call-roster',
        data: {
          'endpointId': endpointId,
          'locale': locale,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(l10n.parentLiveLessonCallFailed);
      }
      return LessonCallTeachers.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: l10n.parentLiveLessonCallFailed,
      );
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

  Future<void> leaveLiveLesson({
    required String childId,
    required String connectionId,
    required String sessionId,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/mobile/parent/children/$childId/live-lesson/leave',
        options: Options(headers: {lessonConnectionHeader: connectionId}),
        data: {'locale': locale, 'sessionId': sessionId},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'ok') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentLiveLessonLeaveFailed),
        );
      }
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<List<ParentChild>> listArchivedChildren({String locale = 'ru'}) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get('/api/mobile/parent/children');
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(_messageFromBody(data, l10n, fallback: l10n.parentLoadChildrenFailed));
      }
      final children = data['archivedChildren'] as List<dynamic>? ?? const [];
      return children
          .map((item) => ParentChild.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentChildDetail> fetchChild(String childId, {String locale = 'ru'}) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get('/api/mobile/parent/children/$childId');
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(_messageFromBody(data, l10n));
      }
      return ParentChildDetail.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentChild> createChild({
    required ChildProfileLegalSubmission legal,
    required CreateChildPayload payload,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/mobile/parent/children',
        data: {
          ...payload.toJson(locale),
          ...legal.toJson(),
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(_messageFromBody(data, l10n, fallback: l10n.parentCreateChildFailed));
      }
      final child = data['child'] as Map<String, dynamic>?;
      if (child == null) {
        throw ParentApiException(l10n.parentCreateChildFailed);
      }
      return ParentChild.fromJson(child);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentChild> updateChild({
    required String childId,
    required CreateChildPayload payload,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.patch(
        '/api/mobile/parent/children/$childId',
        data: payload.toJson(locale),
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(_messageFromBody(data, l10n, fallback: l10n.parentUpdateChildFailed));
      }
      final child = data['child'];
      if (child is! Map) {
        throw ParentApiException(l10n.parentUpdateChildFailed);
      }
      return ParentChild.fromJson(Map<String, dynamic>.from(child));
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentHomeworkListPage> listHomework(
    String childId, {
    ParentHomeworkTab tab = ParentHomeworkTab.due,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/homework',
        queryParameters: {
          'tab': tab.apiValue,
          'locale': locale,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentHomeworkLoadFailed),
        );
      }
      return ParentHomeworkListPage.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentHomeworkPlaySnapshot> fetchHomeworkSnapshot(
    String childId,
    String assignmentId, {
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/homework/$assignmentId',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentHomeworkPlayLoadFailed),
        );
      }
      final snapshot = data['snapshot'];
      if (snapshot is! Map) {
        throw ParentApiException(l10n.parentHomeworkPlayLoadFailed);
      }
      return ParentHomeworkPlaySnapshot.fromJson(
        Map<String, dynamic>.from(snapshot),
      );
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<bool> hasPublishedLarnesCourses({String locale = 'ru'}) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/larnes-courses/available',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.requestFailed),
        );
      }
      return data['hasPublishedCourses'] == true;
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<bool> hasPublishedTrainers({String locale = 'ru'}) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/trainers/available',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.requestFailed),
        );
      }
      return data['available'] == true;
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentTrainerCatalogPage> fetchTrainerCatalog(
    String childId, {
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/trainers/catalog',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentTrainersLoadFailed),
        );
      }
      return ParentTrainerCatalogPage.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<TrainerPlayConfig> fetchTrainerPlayConfig(
    String trainerKey, {
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/trainers/$trainerKey/play-config',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentTrainersPlayConfigLoadFailed),
        );
      }
      return TrainerPlayConfig.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentActivityContextPage> fetchActivityContext(
    String childId, {
    String? place,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/activity/context',
        queryParameters: {
          'locale': locale,
          if (place != null && place.isNotEmpty) 'place': place,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentActivityLoadFailed),
        );
      }
      return ParentActivityContextPage.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentActivityClassesPage> listAttendanceClasses(
    String childId, {
    String? place,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/activity/attendance/classes',
        queryParameters: {
          'locale': locale,
          if (place != null && place.isNotEmpty) 'place': place,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentActivityLoadFailed),
        );
      }
      return ParentActivityClassesPage.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentActivityScheduleDayPage> fetchScheduleDay(
    String childId, {
    String? date,
    String? place,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/activity/schedule/day',
        queryParameters: {
          'locale': locale,
          if (date != null && date.isNotEmpty) 'date': date,
          if (place != null && place.isNotEmpty) 'place': place,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentActivityScheduleNotFound),
        );
      }
      return ParentActivityScheduleDayPage.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentActivityPaymentsPage> fetchPayments(
    String childId, {
    String? place,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/activity/payments',
        queryParameters: {
          'locale': locale,
          if (place != null && place.isNotEmpty) 'place': place,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentActivityLoadFailed),
        );
      }
      return ParentActivityPaymentsPage.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentActivityReceiptDetailPage> fetchPaymentReceipt(
    String childId,
    String batchId, {
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/activity/payments/receipts/$batchId',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentActivityPaymentDetailNotFound),
        );
      }
      return ParentActivityReceiptDetailPage.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentActivityAccrualDetailPage> fetchPaymentAccrual(
    String childId,
    String batchId, {
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/activity/payments/accruals/$batchId',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentActivityPaymentDetailNotFound),
        );
      }
      return ParentActivityAccrualDetailPage.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentAttendanceCalendarPage> fetchAttendanceCalendar(
    String childId,
    String groupId, {
    String? month,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/activity/attendance/$groupId/calendar',
        queryParameters: {
          'locale': locale,
          if (month != null && month.isNotEmpty) 'month': month,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentActivityCalendarNotFound),
        );
      }
      return ParentAttendanceCalendarPage.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<List<ParentDirectionCard>> listDirections(
    String childId, {
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/directions',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentDirectionLoadFailed),
        );
      }
      final directions = data['directions'] as List<dynamic>? ?? const [];
      return directions
          .map(
            (item) => ParentDirectionCard.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<DirectionTrack> fetchDirectionTrack(
    String childId,
    String directionId, {
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/directions/$directionId/programs',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentProgramLoadFailed),
        );
      }
      final track = data['track'];
      if (track is! Map) {
        throw ParentApiException(l10n.parentProgramLoadFailed);
      }
      return DirectionTrack.fromJson(Map<String, dynamic>.from(track));
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentProgramPlaySnapshot> fetchProgramSnapshot(
    String childId,
    String programId, {
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/programs/$programId',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentProgramPlayLoadFailed),
        );
      }
      final snapshot = data['snapshot'];
      if (snapshot is! Map) {
        throw ParentApiException(l10n.parentProgramPlayLoadFailed);
      }
      return ParentProgramPlaySnapshot.fromJson(
        Map<String, dynamic>.from(snapshot),
      );
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentProgramCompleteLessonResult> completeProgramLesson({
    required String childId,
    required String programId,
    required int topicOrdinal,
    required int lessonOrdinal,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/mobile/parent/children/$childId/programs/$programId/complete-lesson',
        data: {
          'topicOrdinal': topicOrdinal,
          'lessonOrdinal': lessonOrdinal,
          'locale': locale,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentProgramPlayCompleteFailed),
        );
      }
      return ParentProgramCompleteLessonResult(
        progressStatus: data['progressStatus'] as String? ?? 'in_progress',
      );
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<void> advanceHomeworkStep({
    required String childId,
    required String assignmentId,
    required int nextStepIndex,
    required int totalSteps,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/mobile/parent/children/$childId/homework/$assignmentId/advance',
        data: {
          'nextStepIndex': nextStepIndex,
          'totalSteps': totalSteps,
          'locale': locale,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentHomeworkPlayAdvanceFailed),
        );
      }
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  /// Рисунок ребёнка на доске из ДЗ; рисунок педагога в него не входит.
  Future<void> saveHomeworkBoardWork({
    required String childId,
    required String assignmentId,
    required String itemId,
    required List<dynamic> elements,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.put(
        '/api/mobile/parent/children/$childId/homework/$assignmentId/board/$itemId',
        data: {'elements': elements, 'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.homeworkBoardSaveFailed),
          code: data?['code'] as String?,
        );
      }
    } on DioException catch (error) {
      final body = _asJsonMap(error.response?.data);
      throw ParentApiException(
        _messageFromBody(body, l10n, fallback: _networkMessage(error, l10n)),
        code: body?['code'] as String?,
      );
    }
  }

  /// Картинка на доску (ДЗ или урок). Ответ — id файла; код ошибки в `ParentApiException.code`.
  Future<String> uploadBoardImage({
    required List<int> bytes,
    required String mimeType,
  }) async {
    try {
      final response = await _client.dio.post(
        '/api/boards/images',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(
            bytes,
            filename: 'board-image',
            contentType: DioMediaType.parse(mimeType),
          ),
        }),
      );
      final data = _asJsonMap(response.data);
      final fileId = data?['fileId'];
      if (data == null || data['status'] != 'success' || fileId is! String) {
        throw ParentApiException('', code: data?['code'] as String?);
      }
      return fileId;
    } on DioException catch (error) {
      final body = _asJsonMap(error.response?.data);
      throw ParentApiException('', code: body?['code'] as String?);
    }
  }

  Future<ChildClassroomQrState> fetchChildClassroomQr(
    String childId, {
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/classroom-qr',
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(_messageFromBody(data, l10n));
      }
      final qr = data['classroomQr'];
      if (qr is! Map) {
        throw ParentApiException(l10n.requestError);
      }
      return ChildClassroomQrState.fromJson(Map<String, dynamic>.from(qr));
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ChildClassroomQrState> mutateChildClassroomQr({
    required String childId,
    required ChildClassroomQrAction action,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/mobile/parent/children/$childId/classroom-qr',
        data: {
          'action': action.name,
          'locale': locale,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(_messageFromBody(data, l10n));
      }
      final qr = data['classroomQr'];
      if (qr is! Map) {
        throw ParentApiException(l10n.requestError);
      }
      return ChildClassroomQrState.fromJson(Map<String, dynamic>.from(qr));
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<void> deleteChild(String childId, {String locale = 'ru'}) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.delete(
        '/api/mobile/parent/children/$childId',
        data: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(_messageFromBody(data, l10n, fallback: l10n.parentDeleteChildFailed));
      }
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<void> restoreChild(String childId, {String locale = 'ru'}) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/mobile/parent/children/$childId/restore',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(_messageFromBody(data, l10n));
      }
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<DsarReceipt> createDataRequest({
    required String description,
    required String requesterEmail,
    required String requesterName,
    required String requestType,
    required String subjectType,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/mobile/dsar',
        data: {
          'description': description,
          'locale': locale,
          'requesterEmail': requesterEmail,
          'requesterName': requesterName,
          'requestType': requestType,
          'subjectType': subjectType,
        },
      );
      final data = _asJsonMap(response.data);
      final number = data?['requestNumber'] as String?;
      final dueAt = DateTime.tryParse(data?['dueAt'] as String? ?? '');
      if (number == null || dueAt == null) {
        throw ParentApiException(l10n.parentAccountSaveFailed);
      }
      return DsarReceipt(requestNumber: number, dueAt: dueAt);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<SafetyCaseReceipt> createSafetyCase({
    required String category,
    required String description,
    required String idempotencyKey,
    required String priority,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/mobile/safety',
        data: {
          'category': category,
          'description': description,
          'idempotencyKey': idempotencyKey,
          'locale': locale,
          'priority': priority,
        },
      );
      final data = _asJsonMap(response.data);
      final number = data?['caseNumber'] as String?;
      final dueAt = DateTime.tryParse(data?['dueAt'] as String? ?? '');
      if (number == null || dueAt == null) {
        throw ParentApiException(l10n.parentAccountSaveFailed);
      }
      return SafetyCaseReceipt(caseNumber: number, dueAt: dueAt);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<List<SafetyCaseSummary>> listSafetyCases({String locale = 'ru'}) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get('/api/mobile/safety');
      final data = _asJsonMap(response.data);
      final rows = data?['cases'] as List<dynamic>? ?? const [];
      return rows.map((raw) {
        final row = Map<String, dynamic>.from(raw as Map);
        return SafetyCaseSummary(
          caseNumber: row['caseNumber'] as String? ?? '',
          receivedAt: DateTime.tryParse(row['receivedAt'] as String? ?? '') ?? DateTime(1970),
          status: row['status'] as String? ?? 'received',
        );
      }).where((item) => item.caseNumber.isNotEmpty).toList();
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentRewardShopsPage> fetchRewardShops(
    String childId, {
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/rewards',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] == 'error') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentRewardsLoadFailed),
        );
      }
      return ParentRewardShopsPage.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<ParentRewardShopDetail> fetchRewardShop(
    String childId,
    String shopId, {
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.get(
        '/api/mobile/parent/children/$childId/rewards/$shopId',
        queryParameters: {'locale': locale},
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] == 'error' || data['shopId'] == null) {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentRewardsLoadFailed),
        );
      }
      return ParentRewardShopDetail.fromJson(data);
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  Future<void> claimRewardItem({
    required String childId,
    required String shopId,
    required String itemId,
    String locale = 'ru',
  }) async {
    final l10n = lookupAppLocalizations(Locale(locale));
    try {
      final response = await _client.dio.post(
        '/api/mobile/parent/children/$childId/rewards/$shopId/claim',
        data: {
          'itemId': itemId,
          'locale': locale,
        },
      );
      final data = _asJsonMap(response.data);
      if (data == null || data['status'] != 'success') {
        throw ParentApiException(
          _messageFromBody(data, l10n, fallback: l10n.parentRewardsLoadFailed),
        );
      }
    } on DioException catch (error) {
      throw _parentApiException(
        error.response?.data,
        l10n,
        fallback: _networkMessage(error, l10n),
      );
    }
  }

  static String _networkMessage(DioException error, AppLocalizations l10n) {
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout) {
      return l10n.noConnection;
    }
    return l10n.requestFailed;
  }
}

class ParentApiException implements Exception {
  const ParentApiException(this.message, {this.code});

  final String message;
  final String? code;

  bool get isFamilySetupRequired => isFamilySetupRequiredCode(code);

  @override
  String toString() => message;
}
