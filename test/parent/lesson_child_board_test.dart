import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/features/parent/models/lesson_child_board.dart';

void main() {
  test('maps confirmed presentation from HTTP and the focused live room', () {
    final snapshot = {
      'focusRoomId': 'breakout',
      'presentation': {'mode': 'conversation', 'revision': 4},
      'rooms': [
        {'id': 'breakout', 'title': 'Room 2'},
      ],
    };
    final http = LessonChildBoard.fromJson({
      ...snapshot,
      'status': 'ok',
      'lessonSessionId': 'lesson',
    })!;
    final live = LessonChildBoard.fromLiveSnapshot(snapshot, 'lesson')!;
    expect(http.presentation, (mode: 'conversation', revision: 4));
    expect(live.presentation, http.presentation);
    expect(live.focusRoomId, 'breakout');
    final main = LessonChildBoard.fromLiveSnapshot({
      'focusRoomId': 'main',
      'presentation': {'mode': 'board', 'revision': 1},
    }, 'lesson')!;
    expect(main.presentation, (mode: 'board', revision: 1));
  });

  test('old or malformed room presentation leaves the default board mode', () {
    for (final presentation in [
      null,
      'conversation',
      {'mode': 'unknown', 'revision': 1},
      {'mode': 'conversation', 'revision': -1},
      {'mode': 'conversation', 'revision': 9007199254740992},
    ]) {
      expect(
        LessonChildBoard.fromLiveSnapshot({
          'focusRoomId': 'main',
          'presentation': presentation,
        }, 'lesson')!.presentation,
        isNull,
      );
    }
  });

  test('maps the abacus from HTTP and scoped live presence', () {
    final snapshot = {'focusRoomId': 'main'};
    final abacus = {
      'session': 'owner-session',
      'generation': 0,
      'revision': 4,
      'value': {
        'x': 450,
        'y': 120,
        'digits': [0, 9, 4],
      },
    };
    final abacuses = [
      {'owner': 'teacher:one', 'mine': false, 'snapshot': abacus},
      {'owner': 'child:one', 'mine': true, 'snapshot': {...abacus, 'value': null}},
    ];
    final live = {'roomId': 'main', 'abacus': abacus, 'abacuses': abacuses};
    final http = LessonChildBoard.fromJson({
      ...snapshot,
      ...live,
      'status': 'ok',
      'lessonSessionId': 'lesson',
    })!;
    final current = LessonChildBoard.fromLiveSnapshot(snapshot, 'lesson', presence: live)!;
    final stale = LessonChildBoard.fromLiveSnapshot(snapshot, 'lesson', presence: {...live, 'roomId': 'other'})!;
    final legacy = LessonChildBoard.fromLiveSnapshot(snapshot, 'lesson', presence: {'roomId': 'main', 'abacus': abacus})!;
    expect(http.abacus, abacus);
    expect(http.abacuses, abacuses);
    expect(current.abacus, abacus);
    expect(current.abacuses, abacuses);
    expect(stale.abacus, isNull);
    expect(stale.abacuses, isNull);
    expect(legacy.abacus, abacus);
    expect(legacy.abacuses, isNull);
  });

  test('retains versioned viewport pins and accepts older servers without pins', () {
    final base = <String, dynamic>{'status': 'ok', 'lessonSessionId': 'lesson', 'focusRoomId': 'main'};
    expect(LessonChildBoard.fromJson(base)!.pins, isEmpty);
    final pins = [{'connectionId': 'tablet', 'leaseId': 'lease', 'revision': 12,
      'pinned': true, 'x': 20, 'y': -90, 'zoom': 1.5}];
    expect(LessonChildBoard.fromJson({...base, 'pins': pins})!.pins, pins);
    expect(LessonChildBoard.fromJson({...base, 'pins': 'invalid'})!.pins, isEmpty);
  });
  test('document replacement generation is preserved while old responses default to zero', () {
    final base = <String, dynamic>{'status': 'ok', 'lessonSessionId': 'lesson', 'focusRoomId': 'main'};
    expect(LessonChildBoard.fromJson(base)!.sceneGeneration, 0);
    expect(LessonChildBoard.fromJson({...base, 'sceneGeneration': 7})!.sceneGeneration, 7);
  });
  test('carries the drawing permission revision from HTTP and live snapshots', () {
    final snapshot = {'focusRoomId': 'main', 'drawMode': 'teacher', 'controlRevision': 3};
    final http = LessonChildBoard.fromJson({...snapshot, 'status': 'ok', 'lessonSessionId': 'lesson'});
    final live = LessonChildBoard.fromLiveSnapshot({...snapshot, 'drawMode': 'all', 'controlRevision': 4}, 'lesson');
    expect(http!.controlRevision, 3);
    expect(live!.controlRevision, 4);
    expect(LessonChildBoard.fromLiveSnapshot({'focusRoomId': 'main'}, 'lesson')!.controlRevision, 0);
  });
  test('the room title remains available for the accessible board name', () {
    final base = {'status': 'ok', 'lessonSessionId': 'lesson', 'focusRoomId': 'room'};
    expect(LessonChildBoard.fromJson(base)!.title, isEmpty);
    expect(
      LessonChildBoard.fromJson({...base, 'title': 'Комната 2'})!.title,
      'Комната 2',
    );
  });

  test('personal runs retain separate children, activation and frozen state', () {
    final board = LessonChildBoard.fromJson({
      'status': 'ok', 'lessonSessionId': 'lesson', 'focusRoomId': 'main',
      'roomEpoch': 3,
      'personalRuns': [
        {
          'id': 'run-one', 'childId': 'child-one', 'activation': 2,
          'stepIndex': 1,
          'steps': [
            {'id': 'first', 'trainerKey': 'digit-find-tap', 'params': {'values': '7'}},
            {'id': 'second', 'trainerKey': 'digit-find-tap', 'params': {'values': '8'}, 'snapshot': {'version': 1, 'payload': {'seed': 42}}},
          ],
          'state': {'answer': '12'},
        },
        {'id': 'run-two', 'childId': 'child-two', 'activation': 1, 'state': {'answer': '7'}},
      ],
    });
    expect(board, isNotNull);
    expect(board!.roomEpoch, 3);
    expect(board.personalRuns.length, 2);
    expect(board.personalRuns.first['activation'], 2);
    expect(board.personalRuns.first['state']['answer'], '12');
    expect(board.personalRuns.first['stepIndex'], 1);
    expect(board.personalRuns.first['steps'][1]['id'], 'second');
    expect(board.personalRuns.first['steps'][1]['params']['values'], '8');
    expect(board.personalRuns.first['steps'][1]['snapshot']['payload']['seed'], 42);
    expect(board.personalRuns.last['state']['answer'], '7');
  });

  test('keeps viewport resize dimensions and corner for the shared SDK', () {
    final resized = LessonChildBoard.fromJson({
      'status': 'ok', 'lessonSessionId': 'lesson', 'focusRoomId': 'main',
      'navigation': [
        {'connectionId': 'tablet', 'x': -100, 'y': 20,
         'resize': {'corner': 'sw', 'width': 400, 'height': 800}},
      ],
    });
    expect(resized!.navigation.single['resize'], {
      'corner': 'sw', 'width': 400, 'height': 800,
    });
  });

  test(
    'preserves a pupil location for one frame in the active trainer card',
    () {
      final board = LessonChildBoard.fromJson({
        'status': 'ok',
        'lessonSessionId': 'lesson',
        'focusRoomId': 'main',
        'presence': [
          {
            'id': 'child:pupil:tablet',
            'childId': 'pupil',
            'viewport': null,
            'location': {'kind': 'trainer', 'runId': 'run', 'cardId': 'card'},
          },
        ],
      });
      expect(board!.presence.single['location'], {
        'kind': 'trainer',
        'runId': 'run',
        'cardId': 'card',
      });
      expect(board.presence.single['viewport'], isNull);
    },
  );

  test('a snapshot without personal runs still decodes its legacy exercise', () {
    final board = LessonChildBoard.fromJson({
      'status': 'ok', 'lessonSessionId': 'lesson', 'focusRoomId': 'main',
      'exercises': [{'instanceId': 'legacy-card'}],
    });
    expect(board!.personalRuns, isEmpty);
    expect(board.exercises.single['instanceId'], 'legacy-card');
  });

  test('participants keep human-readable places beside their educational ID', () {
    final board = LessonChildBoard.fromJson({
      'status': 'ok', 'lessonSessionId': 'lesson', 'focusRoomId': 'main',
      'participants': [
        {'id': 'pupil', 'name': 'Безымянный', 'seatLabels': ['1', 'ПК 2']},
      ],
    });
    expect(board!.participants.single['id'], 'pupil');
    expect(board.participants.single['seatLabels'], ['1', 'ПК 2']);
  });

  test('scoped participant IDs distinguish missing membership from an empty room', () {
    final snapshot = {
      'status': 'ok',
      'lessonSessionId': 'lesson',
      'focusRoomId': 'room',
    };
    expect(LessonChildBoard.fromJson(snapshot)!.participantIds, isNull);
    expect(
      LessonChildBoard.fromJson({...snapshot, 'participantIds': []})!.participantIds,
      isEmpty,
    );
    expect(
      LessonChildBoard.fromJson({
        ...snapshot,
        'participantIds': ['teacher', 'child', false],
      })!.participantIds,
      ['teacher', 'child'],
    );
  });
}
