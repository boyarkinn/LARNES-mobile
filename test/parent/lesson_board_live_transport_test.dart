import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/features/parent/widgets/lesson_board_live_transport.dart';

class Socket implements LessonLiveSocket {
  final controller = StreamController<dynamic>();
  final sent = <Map<String, dynamic>>[];
  bool closed = false;
  @override
  Stream<dynamic> get messages => controller.stream;
  @override
  Future<void> send(String text) async {
    sent.add(Map<String, dynamic>.from(jsonDecode(text) as Map));
  }

  @override
  Future<void> close() async {
    closed = true;
    unawaited(controller.close());
  }
}

const scope = {
  'lessonSessionId': '31313131-3131-4313-8313-313131313131',
  'roomId': 'main',
  'roomEpoch': 0,
  'sceneIdentity': 'child:one',
  'sceneGeneration': 0,
};
void main() {
  test(
    'actual fallback counter stops at WS activation and resumes after loss',
    () {
      fakeAsync((clock) {
        var active = false, pulls = 0;
        final timer = startLessonBoardFallbackPolling(
          pull: () async {
            pulls++;
          },
          socketActive: () => active,
        );
        clock.elapse(const Duration(seconds: 1));
        expect(pulls, 3);
        active = true;
        clock.elapse(const Duration(seconds: 2));
        expect(pulls, 3);
        active = false;
        clock.elapse(const Duration(milliseconds: 500));
        expect(pulls, 4);
        timer.cancel();
      });
    },
  );
  test(
    'real native socket disconnects and receives a new baseline after return',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
          peers = <WebSocket>[],
          hellos = <List<dynamic>>[];
      server.listen((request) async {
        final peer = await WebSocketTransformer.upgrade(request);
        peers.add(peer);
        peer.listen((raw) {
          final frame = jsonDecode(raw as String) as Map;
          if (frame['kind'] == 'hello') {
            hellos.add(frame['features'] as List<dynamic>);
            peer.add(
              jsonEncode({
                'type': 'lesson-board-live',
                'version': 1,
                'kind': 'ready',
                'connectionId': frame['connectionId'],
                'leaseId': 'lease-${peers.length}',
                'scope': scope,
              }),
            );
            peer.add(
              jsonEncode({
                'type': 'lesson-board-live',
                'version': 1,
                'kind': 'state',
              }),
            );
          }
        });
      });
      final states = <bool>[];
      final events = <Map<String, dynamic>>[];
      final transport = LessonBoardLiveTransport(
        apiBase: Uri.parse('http://127.0.0.1:${server.port}'),
        isCurrent: () => true,
        ticket: (_) async => {
          'accepted': true,
          'ticket': 'synthetic-ticket',
          'scope': scope,
        },
        receive: (frame) async => frame['kind'] == 'state' ? 'snapshot' : 'ok',
        changed: states.add,
        observe: events.add,
      );
      Future<void> until(bool Function() done) async {
        final deadline = DateTime.now().add(const Duration(seconds: 4));
        while (!done()) {
          expect(DateTime.now().isBefore(deadline), true);
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }

      try {
        transport.start();
        await until(() => transport.active);
        expect(peers.length, 1);
        expect(events.map((e) => e['action']), ['ticket', 'opened', 'ready']);
        expect(events.first['ticketMs'], greaterThanOrEqualTo(0));
        expect(events.first.containsKey('reason'), isFalse);
        expect(
          await transport.sendSamples([
            {'kind': 'cursor', 'pointer': null},
          ]),
          true,
        );
        await peers.first.close(4001, 'lease-expired');
        await until(() => !transport.active);
        expect(events.last, {
          'connectionId': transport.connectionId,
          'action': 'close',
          'reason': 'lease-expired',
          'closeCode': 4001,
          'fallback': true,
        });
        transport.wake();
        await until(() => transport.active && peers.length == 2);
        expect(states, [true, false, true]);
        expect(events.where((e) => e['action'] == 'ready'), hasLength(2));
        await peers.last.close(4002, 'arbitrary text from the server');
        await until(() => !transport.active);
        expect(events.last['closeCode'], 4002);
        expect(events.last['reason'], 'unknown');
        expect(jsonEncode(events), isNot(contains('arbitrary text')));
        expect(jsonEncode(events), isNot(contains('synthetic-ticket')));
        expect(
          hellos,
          List.filled(2, ['cursor', 'stroke', 'transform', 'state-v2']),
        );
      } finally {
        transport.stop();
        for (final peer in peers) {
          await peer.close();
        }
        await server.close(force: true);
      }
    },
  );
  test(
    'one native socket activates after baseline, pauses polling and fences disposal',
    () async {
      final socket = Socket(), states = <bool>[], frames = <String>[];
      final events = <Map<String, dynamic>>[];
      var ticketCalls = 0;
      final transport = LessonBoardLiveTransport(
        apiBase: Uri.parse('http://127.0.0.1'),
        isCurrent: () => true,
        ticket: (id) async {
          ticketCalls++;
          return {
            'accepted': true,
            'ticket': 'synthetic-ticket',
            'scope': scope,
            'features': [
              'cursor',
              'stroke',
              'transform',
              'state-v2',
              'translate',
              'create-shape',
              'group-move',
              'card-move',
              'tools',
              'teaching-pointer',
              'angle-preview',
              'abacus-preview',
              'abacus-hover',
              'abacus-owners',
              'presentation',
            ],
          };
        },
        connect: (uri) async {
          expect(uri.path, '/api/classroom/lesson-live');
          return socket;
        },
        receive: (frame) async {
          frames.add(frame['kind'] as String);
          return frame['kind'] == 'state' ? 'snapshot' : 'ok';
        },
        changed: states.add,
        observe: events.add,
      );
      transport.start();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(ticketCalls, 1);
      expect(socket.sent.single['kind'], 'hello');
      expect(socket.sent.single['features'], [
        'cursor',
        'stroke',
        'transform',
        'state-v2',
        'translate',
        'create-shape',
        'group-move',
        'card-move',
        'tools',
        'teaching-pointer',
        'angle-preview',
        'abacus-preview',
        'abacus-hover',
        'abacus-owners',
        'presentation',
      ]);
      expect(socket.sent.single.containsKey('leaseId'), false);
      expect(transport.active, false);
      socket.controller.add(
        jsonEncode({
          'type': 'lesson-board-live',
          'version': 1,
          'kind': 'ready',
          'connectionId': transport.connectionId,
          'leaseId': 'lease-one',
          'scope': scope,
        }),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(events.last['action'], 'opened');
      expect(transport.active, isFalse);
      socket.controller.add(
        jsonEncode({
          'type': 'lesson-board-live',
          'version': 1,
          'kind': 'state',
        }),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(transport.active, true);
      expect(states, [true]);
      expect(
        await transport.sendSamples([
          {'kind': 'cursor', 'pointer': null},
        ]),
        true,
      );
      expect(socket.sent.last['leaseId'], 'lease-one');
      transport.sleep();
      expect(transport.active, false);
      expect(socket.closed, true);
      expect(states.last, false);
      expect(events.last['reason'], 'tab-hidden');
      expect(events.last['fallback'], false);
      transport.stop();
      expect(events.where((e) => e['action'] == 'close'), hasLength(1));
    },
  );
  test('a ticket completing after stop cannot open a socket', () async {
    final grant = Completer<Map<String, dynamic>?>();
    final events = <Map<String, dynamic>>[];
    var connections = 0;
    final transport = LessonBoardLiveTransport(
      apiBase: Uri.parse('http://127.0.0.1'),
      isCurrent: () => true,
      ticket: (_) => grant.future,
      connect: (_) async {
        connections++;
        return Socket();
      },
      receive: (_) async => 'ok',
      changed: (_) {},
      observe: events.add,
    );
    transport.start();
    transport.stop();
    grant.complete({
      'accepted': true,
      'ticket': 'synthetic-ticket',
      'scope': scope,
    });
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(connections, 0);
    expect(events.single, {
      'connectionId': transport.connectionId,
      'action': 'close',
      'reason': 'cleanup',
      'fallback': false,
    });
  });

  test('ticket timeout before a socket is active is not a fallback', () {
    fakeAsync((clock) {
      final events = <Map<String, dynamic>>[];
      final transport = LessonBoardLiveTransport(
        apiBase: Uri.parse('http://127.0.0.1'),
        isCurrent: () => true,
        ticket: (_) => Completer<Map<String, dynamic>?>().future,
        receive: (_) async => 'ok',
        changed: (_) {},
        observe: events.add,
      );
      transport.start();
      clock.elapse(const Duration(seconds: 3));
      expect(events.map((e) => e['action']), ['ticket', 'close']);
      expect(events.first['reason'], 'timeout');
      expect(events.last['fallback'], false);
      transport.stop();
    });
  });

  test(
    'sample renewals, report failed renewal and only the first snapshot',
    () {
      fakeAsync((clock) {
        final socket = Socket();
        final events = <Map<String, dynamic>>[];
        var tickets = 0;
        final transport = LessonBoardLiveTransport(
          apiBase: Uri.parse('http://127.0.0.1'),
          isCurrent: () => true,
          ticket: (_) async {
            if (++tickets == 4) {
              return {'accepted': false, 'reason': 'untrusted reason'};
            }
            return {'accepted': true, 'ticket': 'synthetic', 'scope': scope};
          },
          connect: (_) async => socket,
          receive: (frame) async =>
              frame['kind'] == 'state' ? 'snapshot' : 'ok',
          changed: (_) {},
          observe: (event) {
            events.add(event);
            if (event['action'] == 'opened') {
              throw StateError('WebView unavailable');
            }
          },
        );
        transport.start();
        clock.flushMicrotasks();
        for (var i = 0; i < 3; i++) {
          for (final kind in ['ready', 'state']) {
            socket.controller.add(
              jsonEncode({
                'type': 'lesson-board-live',
                'version': 1,
                'kind': kind,
                'connectionId': transport.connectionId,
                'leaseId': 'lease-one',
                'scope': scope,
              }),
            );
          }
          clock.flushMicrotasks();
          expect(transport.active, isTrue);
          clock.elapse(const Duration(milliseconds: 2500));
        }
        expect(tickets, 4);
        expect(events.map((e) => e['action']), [
          'ticket',
          'opened',
          'ready',
          'renew',
          'renew',
          'close',
        ]);
        expect(events[3].containsKey('reason'), isFalse);
        expect(events[4]['reason'], 'unknown');
        expect(events[4]['ticketMs'], isA<int>());
        expect(events.last['fallback'], true);
        expect(transport.active, false);
        expect(jsonEncode(events), isNot(contains('untrusted')));
        transport.stop();
      });
    },
  );
}
