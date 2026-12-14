import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/core/api/api_client.dart';
import 'package:larnes_mobile/core/api/child_session_api_client.dart';
import 'package:larnes_mobile/core/api/lesson_invite_guest_api.dart';
import 'package:larnes_mobile/core/auth/lesson_guest_key_storage.dart';
import 'package:larnes_mobile/core/auth/token_storage.dart';
import 'package:larnes_mobile/core/time/user_time_zone.dart';
import 'package:larnes_mobile/features/kiosk/api/kiosk_lesson_call_api.dart';
import 'package:larnes_mobile/features/parent/models/lesson_child_board.dart';

class _Token extends TokenStorage {
  @override
  Future<String?> readToken() async => 'synthetic-parent';
}

class _Guest extends LessonGuestKeyStorage {
  @override
  Future<String?> readKey() async => 'synthetic-guest';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_timezone');
  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => 'Asia/Tbilisi');
    await UserTimeZone.initialize();
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test('parent, guest and kiosk retain scene and presence refusals on 409', () async {
    const locked = {'accepted': false, 'reason': 'drawing-locked', 'controlRevision': 8};
    const limited = {'accepted': false, 'reason': 'rate-limit', 'retryAfterMs': 24};
    var status = 409;
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    addTearDown(() => dio.close(force: true));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      final refusal = options.data['kind'] == 'scene' ? locked : limited;
      handler.reject(DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: options, statusCode: status, data: refusal),
      ));
    }));
    final client = ApiClient(dio: dio, tokenStorage: _Token());
    final guest = LessonInviteGuestApi(client, storage: _Guest());
    final kiosk = KioskLessonCallApi(ChildSessionApiClient(dio: dio));
    Future<void> check(String kind, Map<String, dynamic>? expected) async {
      final body = {'kind': kind};
      expect(await client.parentApi.requestChildBoard(childId: 'child', body: body), expected);
      expect(await guest.requestBoard(token: 'invite', body: body), expected);
      expect(await kiosk.requestBoard(body), expected);
    }

    await check('scene', locked);
    await check('presence', limited);
    await check('command', null);
    status = 503;
    await check('presence', null);
  });
  for (final guest in [false, true]) {
    test('${guest ? "guest" : "parent"} polling handles ETag, empty 304 and invalidation on failure', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
      final client = ApiClient(dio: dio, tokenStorage: _Token());
      final guestApi = LessonInviteGuestApi(client, storage: _Guest());
      var call = 0;
      String? validator;
      dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
        expect(options.method, 'GET');
        expect(options.queryParameters['link'], 'writer');
        expect(options.validateStatus(304), isTrue);
        if (guest) expect(options.headers[lessonGuestKeyHeader], 'synthetic-guest');
        if (call == 0) {
          expect(options.headers['If-None-Match'], isNull);
          handler.resolve(Response(requestOptions: options, statusCode: 200,
            headers: Headers.fromMap({'etag': ['W/"one"']}),
            data: {'status': 'ok', 'lessonSessionId': 'lesson', 'focusRoomId': 'main',
              'scene': [], 'sceneRevision': 1, 'personalRuns': [{'id': 'active'}]},
          ));
        } else if (call == 1) {
          expect(options.headers['If-None-Match'], 'W/"one"');
          handler.resolve(Response(requestOptions: options, statusCode: 304,
            headers: Headers.fromMap({'etag': ['W/"one"']}), data: null));
        } else {
          handler.reject(DioException(requestOptions: options, type: DioExceptionType.connectionError));
        }
        call++;
      }));
      Future<LessonChildBoard?> fetch() => guest
          ? guestApi.fetchBoard(token: 'invite', link: 'writer', ifNoneMatch: validator,
              onETag: (value) => validator = value)
          : client.parentApi.fetchChildBoard(childId: 'child', link: 'writer', ifNoneMatch: validator,
              onETag: (value) => validator = value);
      final first = await fetch();
      expect(first?.personalRuns.length, 1);
      expect(validator, 'W/"one"');
      expect(await fetch(), isNull); // No replacement body: retain the applied board.
      expect(validator, 'W/"one"');
      expect(first?.personalRuns.length, 1);
      expect(await fetch(), isNull);
      expect(validator, isNull); // Next request must obtain a fresh snapshot.
      dio.close(force: true);
    });
  }
}
