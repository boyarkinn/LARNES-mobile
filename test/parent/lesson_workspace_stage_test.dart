import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/core/config/app_config.dart';
import 'package:larnes_mobile/core/locale/locale_controller.dart';
import 'package:larnes_mobile/core/locale/locale_scope.dart';
import 'package:larnes_mobile/features/parent/models/lesson_call_pass.dart';
import 'package:larnes_mobile/features/parent/models/lesson_child_board.dart';
import 'package:larnes_mobile/features/parent/models/lesson_device_media.dart';
import 'package:larnes_mobile/core/api/kiosk_api.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:larnes_mobile/features/parent/widgets/lesson_call_stage.dart';
import 'package:larnes_mobile/l10n/app_localizations.dart';

class _WebController extends PlatformInAppWebViewController {
  _WebController()
    : super.implementation(
        const PlatformInAppWebViewControllerCreationParams(id: 'test'),
      );
  final scripts = <String>[];
  final handlers = <String, JavaScriptHandlerCallback>{};
  int loads = 0;
  String? origin;
  @override
  void addJavaScriptHandler({
    required String handlerName,
    required JavaScriptHandlerCallback callback,
  }) {
    handlers[handlerName] = callback;
  }

  @override
  Future<dynamic> evaluateJavascript({
    required String source,
    ContentWorld? contentWorld,
  }) async {
    scripts.add(source);
    return null;
  }

  @override
  Future<void> loadData({
    required String data,
    String mimeType = 'text/html',
    String encoding = 'utf8',
    WebUri? baseUrl,
    Uri? androidHistoryUrl,
    WebUri? historyUrl,
    Uri? iosAllowingReadAccessTo,
    WebUri? allowingReadAccessTo,
  }) async {
    origin = baseUrl?.toString();
    loads++;
  }

  @override
  void dispose({bool isKeepAlive = false}) {}
}

class _WebWidget extends PlatformInAppWebViewWidget {
  _WebWidget(super.params, this.controller) : super.implementation();
  final _WebController controller;
  bool created = false;
  @override
  Widget build(BuildContext context) {
    if (!created) {
      created = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => params.onWebViewCreated?.call(
          controllerFromPlatform<InAppWebViewController>(controller),
        ),
      );
    }
    return const SizedBox.expand();
  }

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      params.controllerFromPlatform!(controller) as T;
  @override
  void dispose() {}
}

class _WebPlatform extends InAppWebViewPlatform {
  final controller = _WebController();
  _WebWidget? view;
  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) => view = _WebWidget(params, controller);
}

class _MediaHarness {
  final platform = _WebPlatform();
  final locale = LocaleController();
  final wire = <String, dynamic>{
    'assignment': 'assignment-1',
    'childId': 'child-1',
    'deviceId': 'desk-1',
    'lessonSessionId': 'lesson-1',
    'revision': 0,
    'audio': false,
    'video': false,
    'receive': false,
    'phase': 'idle',
  };
  int passes = 0, boards = 0;
  final boardRequests = <Map<String, dynamic>>[];
  final liveTickets = <Map<String, dynamic>>[];
  Map<String, dynamic>? boardAck = {'accepted': true, 'revision': 7};
  String? boardLink;
  String focusRoomId = 'main';
  int roomEpoch = 0;
  List<String>? participantIds;
  Map<String, dynamic>? presentation;
  final handle = LessonCallStageHandle();
  Future<bool> Function()? leaveLesson;
  int leaves = 0;
  Future<LessonCallPassOutcome> Function()? pass;
  Future<LessonCallTeachers> Function(String endpointId)? claim;
  bool home = false;
  bool captureOnJoin = false;
  Future<void> pump(WidgetTester tester) async {
    rootBundle.evict('assets/call/lesson_call_stage.html');
    rootBundle.evict('assets/call/larnes-board.js');
    rootBundle.evict('assets/call/lesson-media-command.js');
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      'flutter/assets',
      (_) async => ByteData.sublistView(utf8.encode('void 0;')),
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        null,
      );
      rootBundle.evict('assets/call/lesson_call_stage.html');
      rootBundle.evict('assets/call/larnes-board.js');
      rootBundle.evict('assets/call/lesson-media-command.js');
      locale.dispose();
    });
    InAppWebViewPlatform.instance = platform;
    await tester.pumpWidget(
      LocaleScope(
        localeController: locale,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ru'),
          home: Scaffold(
            body: LessonCallStage(
              body: null,
              childId: 'child-1',
              lessonSessionId: 'lesson-1',
              onLeave: () { leaves++; },
              handle: handle,
              leaveLesson: leaveLesson,
              trainerOpen: false,
              workspaceFormat: 'board',
              mediaEnabled: home,
              captureOnJoin: captureOnJoin,
              fetchMedia: home
                  ? null
                  : () async => LessonDeviceMedia.fromJson(wire),
              sendMedia: home
                  ? null
                  : (body) async {
                      if (body['device'] is String) {
                        wire[body['device'] as String] = body['enabled'];
                        wire['revision'] = (wire['revision'] as int) + 1;
                      }
                      if (body['failedDevice'] == 'call') {
                        wire['audio'] = false;
                        wire['video'] = false;
                        wire['revision'] = (wire['revision'] as int) + 1;
                      }
                      if (body['failedDevice'] == 'video' ||
                          body['failedDevice'] == 'audio') {
                        wire[body['failedDevice'] as String] = false;
                        wire['revision'] = (wire['revision'] as int) + 1;
                      }
                      wire['receive'] =
                          wire['audio'] == true || wire['video'] == true;
                      return LessonDeviceMedia.fromJson(wire);
                    },
              fetchPass: (_, {String? assignment}) async {
                passes++;
                if (pass != null) return pass!();
                return const LessonCallPassOutcome.pass(
                  LessonCallPass(
                    displayName: 'Test',
                    domain: 'meet.example.com',
                    jwt: 'synthetic',
                    room: 'lesson',
                    xmppDomain: 'meet.example.com',
                    workspaceFormat: 'board',
                  ),
                );
              },
              claimRoster: ({required endpointId, required locale, assignment}) async {
                return claim == null ? const LessonCallTeachers(ids: [], primary: '') : claim!(endpointId);
              },
              fetchBoard: ({String? link}) async {
                boards++;
                boardLink = link;
                return LessonChildBoard.fromJson({
                  'status': 'ok',
                  'lessonSessionId': 'lesson-1',
                  'focusRoomId': focusRoomId,
                  'roomEpoch': roomEpoch,
                  if (participantIds != null) 'participantIds': participantIds,
                  if (presentation != null) 'presentation': presentation,
                  'scene': [],
                  'exercises': [],
                });
              },
              requestBoard: (body) async {
                if (body['kind'] == 'live-ticket') {
                  liveTickets.add(body);
                  return {'accepted': false, 'reason': 'unavailable'};
                }
                boardRequests.add(body);
                return boardAck;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final web = platform.view!;
    web.params.onLoadStop?.call(
      web.controllerFromPlatform<InAppWebViewController>(platform.controller),
      WebUri(AppConfig.apiBaseUrl),
    );
    await tester.pumpAndSettle();
  }

  Future<void> teacher(WidgetTester tester, String device, bool on) async {
    wire[device] = on;
    wire['receive'] = wire['audio'] == true || wire['video'] == true;
    wire['revision'] = (wire['revision'] as int) + 1;
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  Future<void> emit(
    WidgetTester tester,
    String kind, [
    String detail = '',
  ]) async {
    platform.controller.handlers['lessonCall']!([
      {'kind': kind, 'detail': detail},
    ]);
    await tester.pumpAndSettle();
  }
}

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(appName: 'Test', packageName: 'test.larnes',
      version: '0.0.0', buildNumber: '0', buildSignature: 'test');
  });
  testWidgets(
    'accepted room changes fence old media and follow immediately without the ten second poll',
    (tester) async {
      final f = _MediaHarness()..home = true;
      await f.pump(tester);
      await f.emit(tester, 'joined');
      final before = f.passes;
      f.pass = () async => const LessonCallPassOutcome.pass(
        LessonCallPass(
          displayName: 'Test',
          domain: 'meet.example.com',
          jwt: 'synthetic',
          room: 'breakout-two',
          xmppDomain: 'meet.example.com',
          workspaceFormat: 'board',
        ),
      );
      f.focusRoomId = 'room-2';
      f.participantIds = ['teacher', 'child'];
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(f.passes, greaterThan(before));
      final scripts = f.platform.controller.scripts;
      final hold = scripts.lastIndexOf('holdRoom()');
      final switched = scripts.lastIndexWhere(
        (s) => s.startsWith('switchRoom(') && s.contains('breakout-two'),
      );
      expect(hold, greaterThanOrEqualTo(0));
      expect(switched, greaterThan(hold));
      expect(
        scripts.lastWhere((script) => script.startsWith('setChildRoom(')),
        contains('"participantIds":["teacher","child"]'),
      );
      expect(f.platform.controller.loads, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('renewing the board call holds the room and does not reopen muted devices', (tester) async {
    const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'requestPermissions') {
        return {for (final value in call.arguments as List) value as int: 1};
      }
      return 1;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    final f = _MediaHarness()
      ..home = true
      ..captureOnJoin = true;
    await f.pump(tester);
    await f.emit(tester, 'joined');
    await f.emit(tester, 'camera-off');
    await f.emit(tester, 'mic-off');
    final scripts = f.platform.controller.scripts;
    int starts() => scripts.where((script) {
      return script.startsWith('setDevice(') && script.endsWith(', false)');
    }).length;
    expect(starts(), 2);

    await f.emit(tester, 'renew');
    final hold = scripts.lastIndexOf('holdRoom(false)');
    final renew = scripts.lastIndexWhere((script) => script.startsWith('acceptPass('));
    expect(hold, greaterThanOrEqualTo(0));
    expect(renew, greaterThan(hold));
    expect(scripts, isNot(contains('pauseMedia()')));
    await f.emit(tester, 'joined');
    expect(starts(), 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'a newer board route supersedes an in-flight room pass and queues one immediate follow',
    (tester) async {
      final f = _MediaHarness()..home = true;
      await f.pump(tester);
      await f.emit(tester, 'joined');
      final old = Completer<LessonCallPassOutcome>();
      f.pass = () => old.future;
      f.focusRoomId = 'room-2';
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      f.focusRoomId = 'room-3';
      f.roomEpoch = 1;
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      f.pass = () async => const LessonCallPassOutcome.pass(
        LessonCallPass(
          displayName: 'Test',
          domain: 'meet.example.com',
          jwt: 'synthetic',
          room: 'breakout-three',
          xmppDomain: 'meet.example.com',
          workspaceFormat: 'board',
        ),
      );
      old.complete(
        const LessonCallPassOutcome.pass(
          LessonCallPass(
            displayName: 'Test',
            domain: 'meet.example.com',
            jwt: 'synthetic',
            room: 'breakout-two-stale',
            xmppDomain: 'meet.example.com',
            workspaceFormat: 'board',
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scripts = f.platform.controller.scripts;
      expect(
        scripts.any(
          (s) =>
              s.startsWith('switchRoom(') && s.contains('breakout-two-stale'),
        ),
        false,
      );
      expect(
        scripts.any(
          (s) => s.startsWith('switchRoom(') && s.contains('breakout-three'),
        ),
        true,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );


  testWidgets('an old pending roster claim cannot block the new endpoint or replace its media authority', (tester) async {
    final old = Completer<LessonCallTeachers>(), claimed = <String>[];
    final f = _MediaHarness()..home = true;
    f.claim = (endpoint) async {
      claimed.add(endpoint);
      if (endpoint == 'old-endpoint') return old.future;
      return const LessonCallTeachers(ids: ['teacher'], primary: 'teacher',
        scopeId: 'lesson-1', observers: ['observer-new'], mediaControllers: ['teacher', 'observer-new']);
    };
    await f.pump(tester);
    await f.emit(tester, 'endpoint', 'old-endpoint');
    await f.emit(tester, 'endpoint', 'new-endpoint');
    expect(claimed, ['old-endpoint', 'new-endpoint']);
    expect(f.platform.controller.scripts.any((s) => s.contains(';setTeachers(') && s.contains('observer-new')), true);
    old.complete(const LessonCallTeachers(ids: ['teacher'], primary: 'teacher',
      observers: ['observer-old'], mediaControllers: ['teacher', 'observer-old']));
    await tester.pumpAndSettle();
    expect(f.platform.controller.scripts.any((s) => s.contains(';setTeachers(') && s.contains('observer-old')), false);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'one live UUID per page follows the room without changing the writer link',
    (tester) async {
      final f = _MediaHarness();
      await f.pump(tester);
      const event = 'window.LarnesBoard?.observeTransport?.(';
      Map<String, dynamic> lastPayload(String prefix) {
        final script = f.platform.controller.scripts.lastWhere(
          (s) => s.startsWith(prefix),
        );
        return jsonDecode(script.substring(prefix.length, script.length - 1))
            as Map<String, dynamic>;
      }

      final connection = f.liveTickets.single['connectionId'];
      final link = f.boardLink;
      expect(link, isNotEmpty);
      expect(connection, isNot(link));
      expect(
        connection,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
      void checkRoom(String roomId) {
        final context = lastPayload('setChildRoom(');
        expect(context['link'], link);
        expect(context['liveConnectionId'], connection);
        expect(f.liveTickets.last['link'], link);
        expect(f.liveTickets.last['connectionId'], connection);
        expect(f.liveTickets.last['roomId'], roomId);
        expect(lastPayload(event), {
          'lessonSessionId': 'lesson-1',
          'roomId': roomId,
          'connectionId': connection,
          'action': 'ticket',
          'reason': 'unavailable',
          'ticketMs': greaterThanOrEqualTo(0),
        });
      }

      checkRoom('main');
      f.focusRoomId = 'room-2';
      f.roomEpoch++;
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(f.boardLink, link);
      checkRoom('room-2');
      await tester.pumpWidget(const SizedBox());
      final another = _MediaHarness();
      await another.pump(tester);
      expect(another.liveTickets.single['connectionId'], isNot(connection));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'presence bridge keeps server retry delay and distinguishes missing responses',
    (tester) async {
      final f = _MediaHarness();
      await f.pump(tester);
      final request = f.platform.controller.handlers['boardExercise']!;
      final context = f.platform.controller.scripts.lastWhere(
        (s) => s.startsWith('setChildRoom('),
      );
      final room = jsonDecode(
        context.substring('setChildRoom('.length, context.length - 1),
      );
      final body = {
        'kind': 'presence',
        'connectionId': room['liveConnectionId'],
        'roomId': room['focus'],
        'roomEpoch': room['epoch'],
        'sequence': 1,
      };
      final args = [
        {'gen': room['gen'], 'roomId': room['focus'], 'body': body},
      ];
      f.boardAck = {'accepted': false, 'reason': 'rate-limit', 'retryAfterMs': 24};
      expect(await request(args), f.boardAck);
      expect(f.boardRequests.single, body);
      f.boardAck = null;
      expect(await request(args), {'accepted': false, 'reason': 'unavailable'});
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('scene writes preserve their token and full durable receipt without a call; stale room writes are rejected', (tester) async {
    final token = {'clientId': '29292929-2929-4292-8292-292929292929', 'sequence': 3, 'generation': 0};
    final receipt = {...token, 'durable': true};
    final f = _MediaHarness()..boardAck = {'accepted': true, 'revision': 8, 'receipt': receipt};
    await f.pump(tester);
    final request = f.platform.controller.handlers['boardExercise']!;
    final gen = int.parse(RegExp(r'"gen":(\d+)').allMatches(f.platform.controller.scripts.join('\n')).last.group(1)!);
    final body = {'kind': 'scene', 'lessonSessionId': 'lesson-1', 'roomId': 'main', 'roomEpoch': 0,
      'elements': [{'id': 'stroke'}], 'write': token};
    expect(await request([{'gen': gen, 'roomId': 'main', 'body': body}]), f.boardAck);
    expect(f.boardRequests.single, body);
    expect(f.passes, 0);
    expect(await request([{'gen': gen, 'roomId': 'main', 'body': {...body, 'roomEpoch': 1}}]), {'accepted': false, 'reason': 'wrong-room'});
    expect(f.boardRequests.length, 1);
    f.focusRoomId = 'room-2';
    await tester.pump(const Duration(seconds: 1)); await tester.pumpAndSettle();
    expect(await request([{'gen': gen, 'roomId': 'main', 'body': body}]), {'accepted': false, 'reason': 'wrong-room'});
    expect(f.boardRequests.length, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the shared exercise bridge saves answers and confirms sound without joining a call', (tester) async {
    final f = _MediaHarness();
    await f.pump(tester);
    final request = f.platform.controller.handlers['boardExercise']!;
    int generation() => int.parse(RegExp(r'"gen":(\d+)').allMatches(f.platform.controller.scripts.join('\n')).last.group(1)!);
    final gen = generation();
    for (final kind in ['audio', 'field', 'ready', 'command']) {
      final response = await request([{
        'gen': gen, 'roomId': 'main',
        'body': {'kind': kind, 'roomId': 'main', 'instanceId': 'exercise', 'link': 'untrusted-html-link'},
      }]);
      expect(response, {'accepted': true, 'revision': 7});
    }
    expect(f.boardRequests.map((body) => body['kind']), ['audio', 'field', 'ready', 'command']);
    expect(f.boardRequests[2]['link'], f.boardLink);
    expect(f.passes, 0);
    expect(f.platform.controller.scripts.any((script) => script.startsWith('join(')), isFalse);
    final before = f.boardRequests.length;
    f.focusRoomId = 'room-2';
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(generation(), greaterThan(gen));
    for (final kind in ['ready', 'field', 'command']) {
      expect(await request([{'gen': gen, 'roomId': 'main', 'body': {'kind': kind}}]), {'accepted': false});
    }
    expect(await request([{'gen': generation(), 'roomId': 'room-2', 'body': {'kind': 'register'}}]), {'accepted': false});
    expect(f.boardRequests.length, before);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a failed desk exit keeps the same board and permits a confirmed retry', (tester) async {
    var approved = false;
    final f = _MediaHarness()..leaveLesson = () async => approved;
    await f.pump(tester);
    final board = tester.element(find.byType(InAppWebView));
    await tester.tap(find.byIcon(Icons.call_end));
    await tester.pumpAndSettle();
    expect(find.text('Не удалось выйти из урока.'), findsOneWidget);
    expect(f.platform.controller.scripts, isNot(contains('leave()')));
    expect(tester.element(find.byType(InAppWebView)), same(board));
    final before = f.boards;
    await tester.pump(const Duration(seconds: 1));
    expect(f.boards, greaterThan(before));
    approved = true;
    await tester.tap(find.byIcon(Icons.call_end));
    await tester.pump();
    expect(f.platform.controller.scripts, contains('leave()'));
    await f.emit(tester, 'left');
    expect(f.leaves, 1);
    final after = f.boards;
    await tester.pump(const Duration(seconds: 3));
    expect(f.boards, after);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ending the lesson cancels a pending permission and ignores late bridge events', (tester) async {
    final permission = Completer<Map<int, int>>();
    const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'requestPermissions') return permission.future;
      return 1;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final f = _MediaHarness();
    await f.pump(tester);
    await f.teacher(tester, 'video', true);
    await f.emit(tester, 'joined');
    final ending = f.handle.end();
    await tester.pump();
    await f.emit(tester, 'left');
    await ending;
    permission.complete({Permission.camera.value: 1});
    await f.emit(tester, 'joined');
    await tester.pumpAndSettle();
    expect(f.platform.controller.scripts, isNot(contains('setDevice("video", false)')));
    final before = f.boards;
    await tester.pump(const Duration(seconds: 3));
    expect(f.boards, before);
    expect(f.platform.controller.loads, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('correlated media bridge returns permission denial without claiming camera activation', (tester) async {
    const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'requestPermissions') return {Permission.camera.value: 0};
      return 0;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final f = _MediaHarness()..home = true;
    await f.pump(tester);
    await f.emit(tester, 'joined');
    final permission = f.platform.controller.handlers['lessonMediaPermission']!([
      {'device': 'video', 'muted': false, 'commandId': 'camera-1'},
    ]);
    await tester.pumpAndSettle();
    expect(await permission, {'ok': false, 'reason': 'denied'});
    expect(f.platform.controller.scripts, isNot(contains('setDevice("video", false)')));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('correlated permission is fenced by a newer mute and by lesson exit', (tester) async {
    const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
    var permission = Completer<Map<int, int>>();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'requestPermissions') return permission.future;
      return 1;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final f = _MediaHarness()..home = true;
    await f.pump(tester);
    await f.emit(tester, 'joined');
    final bridge = f.platform.controller.handlers['lessonMediaPermission']!;
    for (final leaving in [false, true]) {
      permission = Completer<Map<int, int>>();
      final pending = bridge([
        {'device': 'video', 'muted': false, 'commandId': 'camera-on-$leaving'},
      ]);
      await tester.pump();
      if (leaving) {
        final ending = f.handle.end();
        await tester.pump();
        await f.emit(tester, 'left');
        await ending;
      } else {
        expect(await bridge([
          {'device': 'video', 'muted': true, 'commandId': 'camera-off'},
        ]), {'ok': true});
      }
      permission.complete({Permission.camera.value: 1});
      await tester.pumpAndSettle();
      expect(await pending, {'ok': false, 'reason': 'superseded'});
    }
    expect(f.platform.controller.scripts, isNot(contains('setDevice("video", false)')));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'a late failed call-pass cannot cancel a newer microphone request',
    (tester) async {
      final reply = Completer<LessonCallPassOutcome>();
      final f = _MediaHarness()..pass = () => reply.future;
      await f.pump(tester);
      await f.teacher(tester, 'video', true);
      await f.teacher(tester, 'video', false);
      f.pass = null;
      await f.teacher(tester, 'audio', true);
      reply.completeError(
        const KioskApiException('old request', code: 'inactive'),
      );
      await tester.pumpAndSettle();
      expect(f.wire['audio'], isTrue);
      expect(f.passes, 2);
      expect(
        f.platform.controller.scripts.any((s) => s.startsWith('join(')),
        isTrue,
      );
      expect(f.platform.controller.loads, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'cancelling camera permission keeps the active microphone connected',
    (tester) async {
      final camera = Completer<Map<int, int>>();
      const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'requestPermissions') {
          final values = List<int>.from(call.arguments as List);
          if (values.contains(Permission.camera.value)) return camera.future;
          return {for (final value in values) value: 1};
        }
        return 1;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final f = _MediaHarness();
      await f.pump(tester);
      await f.teacher(tester, 'audio', true);
      await f.emit(tester, 'joined');
      await f.emit(tester, 'mic-on');
      final pauses = f.platform.controller.scripts
          .where((s) => s == 'pauseMedia()')
          .length;
      await f.teacher(tester, 'video', true);
      await f.teacher(tester, 'video', false);
      camera.complete({Permission.camera.value: 1});
      await tester.pumpAndSettle();
      expect(
        f.platform.controller.scripts,
        isNot(contains('setDevice("video", false)')),
      );
      expect(
        f.platform.controller.scripts,
        contains('setDevice("video", true)'),
      );
      expect(
        f.platform.controller.scripts.where((s) => s == 'pauseMedia()').length,
        pauses,
      );
      expect(f.wire['audio'], isTrue);
      expect(f.platform.controller.loads, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'child can cancel a camera permission prompt and its late grant cannot capture',
    (tester) async {
      final permission = Completer<Map<int, int>>();
      const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'requestPermissions') return permission.future;
        return 1;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final f = _MediaHarness();
      await f.pump(tester);
      await tester.tap(find.byIcon(Icons.videocam_off));
      await tester.pumpAndSettle();
      expect(f.wire['video'], isTrue);
      expect(f.passes, 1);
      await f.emit(tester, 'joined');
      await tester.tap(find.byIcon(Icons.videocam));
      await tester.pumpAndSettle();
      expect(f.wire['video'], isFalse);
      permission.complete({Permission.camera.value: 1});
      await tester.pumpAndSettle();
      expect(
        f.platform.controller.scripts,
        isNot(contains('setDevice("video", false)')),
      );
      expect(f.platform.controller.scripts, contains('pauseMedia()'));
      expect(f.platform.controller.loads, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'home listening remains connected when both own capture devices are off',
    (tester) async {
      const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'requestPermissions') {
          return {
            for (final value in List<int>.from(call.arguments as List))
              value: 1,
          };
        }
        return 1;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final f = _MediaHarness()..home = true;
      await f.pump(tester);
      await f.emit(tester, 'joined');
      await tester.tap(find.byIcon(Icons.videocam_off));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.videocam));
      await tester.pumpAndSettle();
      expect(
        f.platform.controller.scripts,
        contains('setDevice("video", true)'),
      );
      expect(f.platform.controller.scripts, isNot(contains('pauseMedia()')));
      expect(f.passes, 1);
      expect(f.platform.controller.loads, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'teacher start and permission failure keep the native board mounted and polling',
    (tester) async {
      final requests = <List<int>>[];
      const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'requestPermissions') {
          final values = List<int>.from(call.arguments as List);
          requests.add(values);
          return {for (final value in values) value: 1};
        }
        return 1;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final f = _MediaHarness();
      await f.pump(tester);
      final board = tester.element(find.byType(InAppWebView));
      expect(f.passes, 0);
      await f.teacher(tester, 'video', true);
      expect(f.passes, 1);
      expect(
        f.platform.controller.scripts.any((s) => s.startsWith('join(')),
        isTrue,
      );
      await f.emit(tester, 'joined');
      expect(requests, [
        [Permission.camera.value],
      ]);
      await f.emit(tester, 'camera-failed', 'denied');
      expect(f.platform.controller.scripts, contains('pauseMedia()'));
      expect(tester.element(find.byType(InAppWebView)), same(board));
      final before = f.boards;
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(f.boards, greaterThan(before));
      expect(f.platform.controller.loads, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'cancelled call-pass reply never joins and does not reload the native board',
    (tester) async {
      final pending = Completer<LessonCallPassOutcome>();
      final f = _MediaHarness()..pass = () => pending.future;
      await f.pump(tester);
      await f.teacher(tester, 'video', true);
      expect(f.passes, 1);
      await f.teacher(tester, 'video', false);
      pending.complete(
        const LessonCallPassOutcome.pass(
          LessonCallPass(
            displayName: 'Test',
            domain: 'meet.example.com',
            jwt: 'synthetic',
            room: 'lesson',
            xmppDomain: 'meet.example.com',
            workspaceFormat: 'board',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        f.platform.controller.scripts.any((s) => s.startsWith('join(')),
        isFalse,
      );
      expect(f.platform.controller.loads, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'a home pupil still has a board when the video service is unavailable',
    (tester) async {
      final f = _MediaHarness()
        ..home = true
        ..pass = () async =>
            throw KioskApiException('Unavailable', code: 'not_configured');
      await f.pump(tester);
      expect(f.passes, 1);
      expect(find.byType(InAppWebView), findsOneWidget);
      expect(
        f.platform.controller.scripts.any(
          (s) => s.startsWith('openWorkspace('),
        ),
        isTrue,
      );
      final before = f.boards;
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(f.boards, greaterThan(before));
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'room presentation reaches the WebView without changing the board generation',
    (tester) async {
      final f = _MediaHarness()..presentation = {'mode': 'board', 'revision': 0};
      await f.pump(tester);
      final scripts = f.platform.controller.scripts;
      Map<String, dynamic> lastRoomPayload() {
        final script = scripts.lastWhere((value) => value.startsWith('setChildRoom('));
        return jsonDecode(script.substring('setChildRoom('.length, script.length - 1))
            as Map<String, dynamic>;
      }

      final before = lastRoomPayload();
      expect(before['presentation'], {'mode': 'board', 'revision': 0});
      f.presentation = {'mode': 'conversation', 'revision': 1};
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pumpAndSettle();
      final after = lastRoomPayload();
      expect(after['presentation'], {'mode': 'conversation', 'revision': 1});
      expect(after['gen'], before['gen']);
      expect(after['sceneGeneration'], before['sceneGeneration']);
      expect(after['focus'], 'main');
      expect(f.passes, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'the shared pupil stage loads and polls a board without any call-pass request',
    (tester) async {
      // The native WebView is replaced here; actual HTML/SDK execution is a separate check.
      rootBundle.evict('assets/call/lesson_call_stage.html');
      rootBundle.evict('assets/call/larnes-board.js');
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        (message) async {
          final path = utf8.decode(
            message!.buffer.asUint8List(
              message.offsetInBytes,
              message.lengthInBytes,
            ),
          );
          return ByteData.sublistView(
            utf8.encode(path.endsWith('.html') ? '<html></html>' : 'void 0;'),
          );
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMessageHandler(
          'flutter/assets',
          null,
        );
        rootBundle.evict('assets/call/lesson_call_stage.html');
        rootBundle.evict('assets/call/larnes-board.js');
      });
      final platform = _WebPlatform();
      InAppWebViewPlatform.instance = platform;
      final locale = LocaleController();
      var passes = 0, snapshots = 0;
      String? boardLink;
      await tester.pumpWidget(
        LocaleScope(
          localeController: locale,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ru'),
            home: Scaffold(
              body: LessonCallStage(
                body: null,
                childId: 'child-1',
                onLeave: () {},
                trainerOpen: false,
                workspaceFormat: 'board',
                mediaEnabled: false,
                captureOnJoin: false,
                fetchPass: (_, {String? assignment}) async {
                  passes++;
                  return const LessonCallPassOutcome.none();
                },
                fetchBoard: ({String? link}) async {
                  snapshots++;
                  boardLink = link;
                  return LessonChildBoard.fromJson({
                    'status': 'ok',
                    'lessonSessionId': 'lesson-1',
                    'focusRoomId': 'main',
                    'roomEpoch': 0,
                    'sceneRevision': 1,
                    'scene': [],
                    'exercises': [],
                  });
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(Uri.parse(platform.controller.origin!).origin, Uri.parse(AppConfig.apiBaseUrl).origin);
      final web = platform.view!;
      web.params.onLoadStop?.call(
        web.controllerFromPlatform<InAppWebViewController>(platform.controller),
        WebUri(AppConfig.apiBaseUrl),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 550));
      expect(snapshots, greaterThan(0));
      expect(boardLink, isNotEmpty);
      expect(passes, 0);
      expect(
        platform.controller.scripts.any(
          (value) => value.startsWith('openWorkspace('),
        ),
        isTrue,
      );
      expect(
        platform.controller.scripts.any(
          (value) => value.startsWith('setChildRoom('),
        ),
        isTrue,
      );
      expect(
        platform.controller.scripts.any(
          (value) =>
              value.startsWith('join(') || value.startsWith('acceptPass('),
        ),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox());
      locale.dispose();
    },
  );
}
