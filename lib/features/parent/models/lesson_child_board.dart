class LessonChildBoard {
  const LessonChildBoard({
    required this.drawMode,
    this.controlRevision = 0,
    required this.exercises,
    required this.focusRoomId,
    required this.lessonSessionId,
    required this.roomEpoch,
    required this.scene,
    required this.sceneRevision,
    this.serverNow = 0,
    this.presence = const [],
    this.navigation = const [],
    this.pins = const [],
    this.sceneGeneration = 0,
    this.participants = const [],
    this.participantIds,
    this.personalRuns = const [],
    this.presentation,
    this.videos,
    this.rulerScale,
    this.abacus,
    this.abacuses,
    required this.sound,
    required this.title,
  });

  final String drawMode;
  final int controlRevision;
  final List<Map<String, dynamic>> exercises;
  final String focusRoomId;
  final String lessonSessionId;
  final int roomEpoch;
  final List<dynamic> scene;
  final int sceneRevision;
  final int serverNow;
  final List<dynamic> presence;
  final List<dynamic> navigation;
  final List<dynamic> pins;
  final int sceneGeneration;
  final List<dynamic> participants;
  final List<String>? participantIds;
  final List<dynamic> personalRuns;
  final ({String mode, int revision})? presentation;
  final Map<String, dynamic>? videos;
  final num? rulerScale;
  final Map<String, dynamic>? abacus;
  final List<dynamic>? abacuses;
  final String sound;
  final String title;

  /// v2 is decoded/assembled by the shared SDK; native only maps its validated projection.
  static LessonChildBoard? fromLiveSnapshot(
    Map<String, dynamic> snapshot,
    String lessonSessionId, {
    Map<String, dynamic>? presence,
  }) {
    final rooms = snapshot['rooms'];
    Map<dynamic, dynamic>? room;
    if (rooms is List) {
      for (final value in rooms) {
        if (value is Map && value['id'] == snapshot['focusRoomId']) {
          room = value;
          break;
        }
      }
    }
    return fromJson({
      ...snapshot,
      'status': 'ok',
      'lessonSessionId': lessonSessionId,
      'exercises': snapshot['room'] ?? const [],
      'sound': room?['sound'] ?? 'main',
      'title': room?['title'] ?? '',
      if (presence != null) ...{
        'presence': presence['peers'] ?? const [],
        'navigation': presence['navigation'] ?? const [],
        'pins': presence['pins'] ?? const [],
        'rulerScale': presence['rulerScale'],
        if (presence['roomId'] == snapshot['focusRoomId']) ...{
          'abacus': presence['abacus'],
          'abacuses': presence['abacuses'],
        },
      },
    });
  }

  static LessonChildBoard? fromJson(Map<String, dynamic>? json) {
    if (json == null || json['status'] != 'ok') {
      return null;
    }
    final session = json['lessonSessionId'];
    final focus = json['focusRoomId'];
    if (session is! String ||
        session.isEmpty ||
        focus is! String ||
        focus.isEmpty) {
      return null;
    }
    final exercises = <Map<String, dynamic>>[];
    final rawExercises = json['exercises'];
    if (rawExercises is List) {
      for (final item in rawExercises) {
        if (item is Map) {
          exercises.add(Map<String, dynamic>.from(item));
        }
      }
    }
    final scene = json['scene'];
    final revision = json['sceneRevision'];
    final epoch = json['roomEpoch'];
    final participantIds = json['participantIds'];
    final rawPresentation = json['presentation'];
    final viewMode = rawPresentation is Map ? rawPresentation['mode'] : null;
    final viewRevision = rawPresentation is Map
        ? rawPresentation['revision']
        : null;
    return LessonChildBoard(
      drawMode: json['drawMode'] == 'all' ? 'all' : 'teacher',
      controlRevision: json['controlRevision'] is int ? json['controlRevision'] as int : 0,
      exercises: exercises,
      focusRoomId: focus,
      lessonSessionId: session,
      roomEpoch: epoch is int ? epoch : 0,
      scene: scene is List ? scene : const [],
      sceneRevision: revision is int ? revision : 0,
      serverNow: json['serverNow'] is int ? json['serverNow'] as int : 0,
      presence: json['presence'] is List ? json['presence'] as List : const [],
      navigation: json['navigation'] is List
          ? json['navigation'] as List
          : const [],
      pins: json['pins'] is List ? json['pins'] as List : const [],
      sceneGeneration: json['sceneGeneration'] is int
          ? json['sceneGeneration'] as int
          : 0,
      personalRuns: json['personalRuns'] is List
          ? json['personalRuns'] as List
          : const [],
      presentation:
          viewMode is String &&
              (viewMode == 'board' || viewMode == 'conversation') &&
              viewRevision is int &&
              viewRevision >= 0 &&
              viewRevision <= 9007199254740991
          ? (mode: viewMode, revision: viewRevision)
          : null,
      videos: json['videos'] is Map
          ? Map<String, dynamic>.from(json['videos'] as Map)
          : null,
      participants: json['participants'] is List
          ? json['participants'] as List
          : const [],
      participantIds: participantIds is List
          ? participantIds.whereType<String>().toList(growable: false)
          : null,
      rulerScale: json['rulerScale'] is num ? json['rulerScale'] as num : null,
      abacus: json['abacus'] is Map
          ? Map<String, dynamic>.from(json['abacus'] as Map)
          : null,
      abacuses: json['abacuses'] is List ? json['abacuses'] as List : null,
      sound: json['sound'] is String ? json['sound'] as String : 'main',
      title: json['title'] is String ? json['title'] as String : '',
    );
  }

  String get instanceKey => exercises
      .map((item) {
        final resources = item['resources'];
        final fence = resources is Map ? resources['fence'] : '';
        return '${item['instanceId']}:${item['instanceGeneration']}:${item['revision']}:${item['stepIndex']}:$fence';
      })
      .join(',');
}
