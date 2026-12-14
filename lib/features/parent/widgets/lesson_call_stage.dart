import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:larnes_mobile/trainers/audio/trainer_error_reporter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:larnes_mobile/app/theme/parent_theme.dart';
import 'package:larnes_mobile/core/api/kiosk_api.dart';
import 'package:larnes_mobile/core/api/parent_api.dart';
import 'package:larnes_mobile/core/auth/auth_scope.dart';
import 'package:larnes_mobile/core/config/app_config.dart';
import 'package:larnes_mobile/core/locale/locale_scope.dart';
import 'package:larnes_mobile/features/parent/models/lesson_call_pass.dart';
import 'package:larnes_mobile/features/parent/models/lesson_child_board.dart';
import 'package:larnes_mobile/features/parent/models/lesson_device_media.dart';
import 'package:larnes_mobile/features/parent/widgets/lesson_device_media_controller.dart';
import 'package:larnes_mobile/features/parent/widgets/board_image_bridge.dart';
import 'package:larnes_mobile/features/parent/widgets/lesson_board_video_transport.dart';
import 'package:larnes_mobile/features/parent/widgets/lesson_board_live_transport.dart';
import 'package:larnes_mobile/features/messenger/messenger_panel.dart';
import 'package:larnes_mobile/features/messenger/messenger_api.dart';
import 'package:larnes_mobile/features/messenger/messenger_room.dart';
import 'package:larnes_mobile/features/messenger/messenger_scope.dart';
import 'package:larnes_mobile/features/messenger/message_sound.dart';
import 'package:larnes_mobile/features/parent/widgets/lesson_call_dock.dart';
import 'package:larnes_mobile/l10n/l10n_extensions.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';

enum _LessonCallLink { none, reconnecting, lost, closed, failed }

class LessonCallStageHandle {
  Future<void> Function()? _end;

  void attach(Future<void> Function() end) {
    _end = end;
  }

  void detach(Future<void> Function() end) {
    if (_end == end) {
      _end = null;
    }
  }

  Future<void> end() {
    final end = _end;
    if (end == null) {
      return Future<void>.value();
    }
    return end();
  }
}

class LessonCallStage extends StatefulWidget {
  const LessonCallStage({
    super.key,
    required this.body,
    required this.childId,
    required this.onLeave,
    this.leaveLesson,
    required this.trainerOpen,
    this.inviteToken,
    this.fetchPass,
    this.fetchBoard,
    this.sendBoard,
    this.requestBoard,
    this.claimRoster,
    this.handle,
    this.captureOnJoin = true,
    this.mediaEnabled = true,
    this.workspaceFormat = 'board',
    this.lessonSessionId,
    this.fetchMedia,
    this.sendMedia,
    this.messenger,
  });

  final Widget? body;
  final String childId;
  final VoidCallback onLeave;
  final Future<bool> Function()? leaveLesson;
  final bool trainerOpen;
  final String? inviteToken;
  final LessonCallStageHandle? handle;
  final bool captureOnJoin;
  final bool mediaEnabled;
  final String workspaceFormat;
  final String? lessonSessionId;
  final Future<LessonDeviceMedia?> Function()? fetchMedia;
  final Future<LessonDeviceMedia?> Function(Map<String, dynamic>)? sendMedia;
  final MessengerScope? messenger;
  final Future<LessonCallPassOutcome> Function(
    String locale, {
    String? assignment,
  })?
  fetchPass;
  final Future<LessonChildBoard?> Function({String? link})? fetchBoard;
  final Future<bool> Function(Map<String, dynamic> body)? sendBoard;
  final Future<Map<String, dynamic>?> Function(Map<String, dynamic> body)?
  requestBoard;
  final Future<LessonCallTeachers> Function({
    required String endpointId,
    required String locale,
    String? assignment,
  })?
  claimRoster;

  @override
  State<LessonCallStage> createState() => _LessonCallStageState();
}

class _LessonCallStageState extends State<LessonCallStage>
    with WidgetsBindingObserver {
  Map<String, Object?> _clientVersion = const {};
  InAppWebViewController? _web;
  LessonCallPass? _pass;
  String? _html;
  bool _loading = true;
  bool _joined = false;
  bool _inRoom = false;
  bool _hasJoinedMedia = false;
  bool _boardWidgets = false;
  String _boardAudioReady = '';
  bool _cameraOn = false;
  bool _micOn = false;
  bool _cameraLive = false;
  bool _micLive = false;
  bool _hearBlocked = false;
  bool _hearBusy = false;
  bool _starting = false;
  bool _awaitingPage = false;
  String? _claimingScope;
  bool _renewing = false;
  int _callGen = 0;
  int _pageGen = 0;
  int _cameraSeq = 0;
  int _micSeq = 0;
  String? _cameraNote;
  String? _micNote;
  String? _endpointId;
  Timer? _roster;
  Timer? _chromeTimer;
  bool _chromeOpen = false;
  String _mode = 'grid';
  Completer<void>? _left;
  Future<void>? _ending;
  bool _ended = false;
  bool _leavingDesk = false;
  bool _leaveFailed = false;
  _LessonCallLink _link = _LessonCallLink.none;
  String _movingDomain = '';
  bool _holding = false;
  Timer? _soundTimer;
  bool _following = false;
  bool _followAgain = false;
  int _mediaRouteRevision = 0;
  Timer? _boardTimer;
  LessonBoardLiveTransport? _boardLive;
  bool _boardForeground = true;
  String _boardLiveIdentity = '';
  Map<String, dynamic>? _livePresence;
  bool _boardBusy = false;
  int _boardGen = 1;
  String _boardKey = '';
  String? _boardETag;
  int _boardCacheGeneration = 0;
  String get _boardCacheScope =>
      '${widget.childId}|${widget.lessonSessionId}|${widget.inviteToken}|$_boardLink|$_pageGen';

  void _invalidateBoardCache() {
    _boardETag = null;
    _boardCacheGeneration++;
  }

  MessengerRoom? _messenger;
  bool _messengerOpen = false;
  final _workspaceMessengerApi = MessengerApi();
  int _messengerBridgeEpoch = 0;
  String get _messengerBridgeIdentity =>
      '${widget.messenger?.sessionKey ?? ''}:$_messengerBridgeEpoch:$_pageGen';
  LessonChildBoard? _board;
  LessonBoardVideoTransport? _boardVideo;
  String _boardVideoIdentity = '';
  late final String _boardLink;
  String? _liveConnectionId;
  LessonDeviceMediaController? _desk;
  bool _pageReady = false;
  bool _deskStarting = false;
  bool _applyingDesk = false;
  int _deskAttempt = -1;
  String _deskAssignment = '';
  bool get _mediaWanted => _desk?.needed ?? widget.mediaEnabled;

  bool get _boardWorkspace => true;

  /// Урок открыт входом родителя, а не гостевой ссылкой или экраном класса.
  bool get _parentSession =>
      widget.inviteToken == null &&
      widget.fetchPass == null &&
      widget.claimRoster == null;

  @override
  void initState() {
    super.initState();
    unawaited(
      nativeTrainerVersionMetadata().then((version) {
        _clientVersion = version;
      }),
    );
    _boardLink =
        '${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}${identityHashCode(this).toRadixString(16)}';
    widget.handle?.attach(endCall);
    WidgetsBinding.instance.addObserver(this);
    _attachMessenger();
    unawaited(NativeMessageSound.load());
    NativeMessageSound.enabled.addListener(_onMessenger);
    if (widget.fetchMedia != null &&
        widget.sendMedia != null &&
        widget.lessonSessionId != null) {
      _desk = LessonDeviceMediaController(
        childId: widget.childId,
        lessonSessionId: widget.lessonSessionId!,
        fetch: widget.fetchMedia!,
        send: widget.sendMedia!,
      )..addListener(_onDeskMedia);
    }
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _boardForeground = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      _boardLive?.wake();
      _watchBoard();
    } else {
      _boardLive?.sleep();
      _boardTimer?.cancel();
      _boardTimer = null;
    }
    _invalidateBoardCache();
    if (state == AppLifecycleState.resumed) {
      _messenger?.resume();
    } else {
      _messenger?.pause();
    }
    if (!_ended) {
      unawaited(_setAppVisibility(state == AppLifecycleState.resumed));
    }
    if (state != AppLifecycleState.resumed || _ended) {
      return;
    }
    unawaited(_followRoom());
    unawaited(_pullBoard());
  }

  Future<void> _setAppVisibility(bool visible) async {
    try {
      await _web?.evaluateJavascript(
        source:
            'if (typeof setLessonAppVisible === "function") setLessonAppVisible($visible)',
      );
    } catch (_) {
      // The WebView may already be gone or still installing the lesson page.
    }
  }

  Future<void> _load() async {
    final html = await rootBundle.loadString(
      'assets/call/lesson_call_stage.html',
    );
    if (!mounted || _ended) {
      return;
    }

    _html = html;
    _desk?.start();
    if (_boardWorkspace) {
      _watchBoard();
      _tryStart();
    }
    if (!widget.mediaEnabled) {
      setState(() => _loading = false);
      if (_boardWorkspace) _watchBoard();
      _tryStart();
      return;
    }
    await _openPass();
  }

  void _onDeskMedia() {
    final desk = _desk;
    if (!mounted || _ended || desk == null) return;
    unawaited(_syncLessonChrome());
    final media = desk.media;
    final changed = media != null && _deskAssignment != media.assignment;
    if (changed) {
      if (widget.messenger != null)
        _workspaceMessengerApi.cancelScope(widget.messenger!);
      _deskAssignment = media.assignment;
      _deskAttempt = -1;
      _messengerBridgeEpoch++;
    }
    if (!_mediaWanted || changed) {
      final hadMedia = _pass != null || _joined || _inRoom || _deskStarting;
      setState(() {
        _retireCall();
        _joined = false;
        _pass = null;
        _holding = false;
        _link = desk.failed || media?.error != null
            ? _LessonCallLink.failed
            : _LessonCallLink.none;
      });
      _roster?.cancel();
      _roster = null;
      _soundTimer?.cancel();
      _soundTimer = null;
      if (hadMedia) unawaited(_stopSession());
      if (!_mediaWanted) return;
    } else {
      setState(() {});
    }
    if (_inRoom) {
      // A mute must cancel its own pending permission immediately, even while
      // the other capture device keeps this conference connected.
      for (final device in ['video', 'audio']) {
        final wanted =
            desk.requested(device) &&
            (device == 'video' ? media?.video == true : media?.audio == true);
        final actual = device == 'video' ? _cameraOn : _micOn;
        if (!wanted && actual) {
          if (device == 'video') {
            _cameraSeq++;
            _cameraOn = false;
            _cameraLive = false;
          } else {
            _micSeq++;
            _micOn = false;
            _micLive = false;
          }
          unawaited(
            _web?.evaluateJavascript(
              source: 'setDevice(${jsonEncode(device)}, true)',
            ),
          );
        }
      }
      unawaited(_applyDeskDevices());
      return;
    }
    if (!_pageReady ||
        _deskStarting ||
        media == null ||
        _deskAttempt == media.revision)
      return;
    _deskAttempt = media.revision;
    _deskStarting = true;
    unawaited(
      _openPass().whenComplete(() {
        _deskStarting = false;
        if (mounted &&
            !_ended &&
            _mediaWanted &&
            !_inRoom &&
            _deskAttempt != _desk?.media?.revision)
          _onDeskMedia();
      }),
    );
  }

  Future<void> _applyDeskDevices() async {
    if (_applyingDesk || _desk == null || !_inRoom) return;
    _applyingDesk = true;
    try {
      for (final device in ['video', 'audio']) {
        if (!mounted || !_inRoom || !_mediaWanted) return;
        final on =
            _desk!.requested(device) &&
            (device == 'audio'
                ? _desk!.media?.audio == true
                : _desk!.media?.video == true);
        final actual = device == 'video' ? _cameraOn : _micOn;
        if (on != actual) await _setDeviceWish(device, !on);
      }
    } finally {
      _applyingDesk = false;
    }
  }

  Future<LessonCallPassOutcome> _fetchPass() async {
    final locale = LocaleScope.read(context).localeCode;
    final injected = widget.fetchPass;
    if (injected != null) {
      return injected(locale, assignment: _desk?.media?.assignment);
    }
    final invite = widget.inviteToken;
    if (invite == null) {
      return AuthScope.of(
        context,
      ).parentApi.fetchLessonCallPass(childId: widget.childId, locale: locale);
    }
    return AuthScope.of(
      context,
    ).lessonInviteGuestApi.fetchLessonCallPass(token: invite, locale: locale);
  }

  Future<void> _openPass() async {
    final gen = _callGen;
    try {
      final outcome = await _fetchPass();
      if (!mounted ||
          _ended ||
          gen != _callGen ||
          (_desk != null && !_mediaWanted)) {
        return;
      }
      if (outcome.moving) {
        setState(() {
          _holding = true;
          _loading = false;
          _movingDomain = outcome.domain;
        });
        _watchSound();
        _watchBoard();
        _tryStart();
        return;
      }
      final pass = outcome.pass;
      setState(() {
        _pass = pass;
        _loading = false;
        _link = pass == null ? _LessonCallLink.failed : _LessonCallLink.none;
      });
      if (pass?.workspaceFormat == 'board') {
        _watchSound();
        _watchBoard();
      }
      if (_boardWorkspace && _pageReady) {
        await _join();
      } else {
        _tryStart();
      }
    } on ParentApiException catch (error) {
      if (gen == _callGen && !_ended && (_desk == null || _mediaWanted))
        _failOpen(error.code);
    } on KioskApiException catch (error) {
      if (gen == _callGen && !_ended && (_desk == null || _mediaWanted))
        _failOpen(error.code);
    } catch (_) {
      if (gen == _callGen && !_ended && (_desk == null || _mediaWanted))
        _failOpen(null);
    }
  }

  void _failOpen(String? code) {
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _link = code == 'inactive' && !_boardWorkspace
          ? _LessonCallLink.closed
          : _LessonCallLink.failed;
    });
    if (_desk != null)
      unawaited(_desk!.report(failedDevice: 'call', error: 'failed'));
  }

  Future<void> _renewPass() async {
    if (!_mediaWanted || _renewing || _link == _LessonCallLink.closed) {
      return;
    }
    _renewing = true;
    var callGen = _callGen;
    try {
      setState(() {
        _retireCall();
        _link = _LessonCallLink.reconnecting;
      });
      callGen = _callGen;
      // A managed desk reapplies the latest approved devices after reconnecting.
      await _stopSession(keepLocalTracks: _boardWorkspace && _desk == null);
      if (!_renewStill(callGen)) {
        return;
      }
      final outcome = await _fetchPass();
      if (!_renewStill(callGen)) {
        return;
      }
      if (outcome.moving) {
        setState(() {
          _holding = true;
          _movingDomain = outcome.domain.isEmpty
              ? _movingDomain
              : outcome.domain;
        });
        await _web?.evaluateJavascript(source: 'holdRoom()');
        return;
      }
      final pass = outcome.pass;
      if (pass == null) {
        setState(() => _link = _LessonCallLink.failed);
        await _web?.evaluateJavascript(source: 'renewFailed("failed")');
        return;
      }
      setState(() => _pass = pass);
      if (!_renewStill(callGen)) {
        return;
      }
      final web = _web;
      if (web == null || _html == null || !_starting) {
        _tryStart();
        return;
      }
      await web.evaluateJavascript(
        source: 'acceptPass(${jsonEncode(pass.toStageJson())})',
      );
    } on ParentApiException catch (error) {
      await _failRenew(error.code, callGen);
    } on KioskApiException catch (error) {
      await _failRenew(error.code, callGen);
    } finally {
      _renewing = false;
    }
  }

  Future<void> _failRenew(String? code, int callGen) async {
    if (!_renewStill(callGen)) {
      return;
    }
    final closed = code == 'inactive' && !_boardWorkspace;
    setState(
      () => _link = closed ? _LessonCallLink.closed : _LessonCallLink.failed,
    );
    await _web?.evaluateJavascript(
      source: 'renewFailed(${jsonEncode(closed ? "inactive" : "failed")})',
    );
  }

  void _stopRoster(String? code) {
    if (code == 'inactive' || code == 'forbidden') {
      _roster?.cancel();
      _roster = null;
      if (!_boardWorkspace) {
        _boardTimer?.cancel();
        _boardTimer = null;
      }
    }
    if ((code == 'inactive' || code == 'forbidden') && mounted) {
      setState(() {
        _retireCall();
        _link = _boardWorkspace
            ? _LessonCallLink.failed
            : _LessonCallLink.closed;
      });
      unawaited(_stopSession());
    }
  }

  bool _renewStill(int callGen) {
    return mounted && callGen == _callGen && _link != _LessonCallLink.closed;
  }

  void _watchSound() {
    if (_soundTimer != null) return;
    _soundTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(_followRoom());
    });
  }

  Future<void> _followRoom() async {
    if (!mounted ||
        !_mediaWanted ||
        _ended ||
        _link == _LessonCallLink.closed) {
      return;
    }
    if (_following) {
      _followAgain = true;
      return;
    }
    _following = true;
    final routeRevision = _mediaRouteRevision;
    final callGeneration = _callGen;
    try {
      final outcome = await _fetchPass();
      if (!mounted ||
          _ended ||
          !_mediaWanted ||
          callGeneration != _callGen ||
          routeRevision != _mediaRouteRevision) {
        return;
      }
      if (outcome.moving) {
        setState(() {
          _holding = true;
          _loading = false;
          _movingDomain = outcome.domain.isEmpty
              ? _movingDomain
              : outcome.domain;
        });
        await _web?.evaluateJavascript(source: 'holdRoom()');
        return;
      }
      final pass = outcome.pass;
      if (pass == null || pass.workspaceFormat != 'board') return;
      final previous = _pass?.addressKey;
      setState(() {
        _holding = false;
        _pass = pass;
        _loading = false;
      });
      _watchSound();
      if (previous == pass.addressKey && _inRoom) return;
      await _web?.evaluateJavascript(
        source: 'switchRoom(${jsonEncode(pass.toStageJson())})',
      );
    } catch (_) {
      // A failed refresh does not put the child back into the shared call.
    } finally {
      _following = false;
      if (_followAgain) {
        _followAgain = false;
        unawaited(_followRoom());
      }
    }
  }

  void _watchBoard() {
    if (!_boardForeground || _ended || !mounted) return;
    if (_boardLive?.active == true) return;
    if (_boardTimer != null) return;
    _boardTimer = startLessonBoardFallbackPolling(
      pull: _pullBoard,
      socketActive: () => _boardLive?.active == true,
    );
  }

  Future<LessonChildBoard?> _fetchBoard({void Function(String?)? onETag}) {
    final injected = widget.fetchBoard;
    if (injected != null) return injected(link: _boardLink);
    final invite = widget.inviteToken;
    if (invite != null) {
      return AuthScope.of(context).lessonInviteGuestApi.fetchBoard(
        token: invite,
        link: _boardLink,
        ifNoneMatch: _boardETag,
        onETag: onETag,
      );
    }
    return AuthScope.of(context).parentApi.fetchChildBoard(
      childId: widget.childId,
      link: _boardLink,
      ifNoneMatch: _boardETag,
      onETag: onETag,
    );
  }

  Future<bool> _sendBoard(Map<String, dynamic> body) {
    final injected = widget.sendBoard;
    if (injected != null) return injected(body);
    final invite = widget.inviteToken;
    if (invite != null) {
      return AuthScope.of(
        context,
      ).lessonInviteGuestApi.sendBoard(token: invite, body: body);
    }
    return AuthScope.of(
      context,
    ).parentApi.sendChildBoard(childId: widget.childId, body: body);
  }

  Future<void> _pullBoard() async {
    if (!_boardForeground) return;
    if (_boardBusy || _ended || !mounted) return;
    if (!_boardWorkspace && !_holding) return;
    _boardBusy = true;
    final generation = _boardCacheGeneration, scope = _boardCacheScope;
    bool current() =>
        mounted &&
        !_ended &&
        generation == _boardCacheGeneration &&
        scope == _boardCacheScope;
    String? receivedETag;
    try {
      final board = await _fetchBoard(onETag: (value) => receivedETag = value);
      if (!current()) return;
      if (board == null) {
        // 304 preserves the applied board; failures invalidate the next validator.
        _boardETag = receivedETag;
        return;
      }
      if (widget.lessonSessionId != null &&
          board.lessonSessionId != widget.lessonSessionId) {
        _boardETag = null;
        return;
      }
      await _applyBoard(board);
      // Only acknowledge a snapshot after it reached this WebView generation.
      if (current()) _boardETag = _web == null ? null : receivedETag;
    } catch (_) {
      // A missed snapshot does not end the lesson or the call.
      if (current()) _boardETag = null;
    } finally {
      _boardBusy = false;
    }
  }

  Future<void> _applyBoard(LessonChildBoard board) async {
    final key =
        '${board.focusRoomId}|${board.roomEpoch}|${board.sceneGeneration}|${board.instanceKey}';
    final previous = _board;
    final mediaRouteChanged =
        previous != null &&
        (previous.focusRoomId != board.focusRoomId ||
            previous.roomEpoch != board.roomEpoch);
    if (key != _boardKey) {
      _boardKey = key;
      _boardGen += 1;
    }
    _board = board;
    if (previous?.lessonSessionId != board.lessonSessionId) _closeBoardVideo();
    if (mediaRouteChanged) {
      _closeBoardVideo();
      _mediaRouteRevision += 1;
      if (_mediaWanted) {
        // Fence old-room audio before asking for the next scoped call pass.
        _callGen += 1;
        _endpointId = null;
        _holding = true;
        _inRoom = false;
        await _web?.evaluateJavascript(source: 'holdRoom()');
        if (!mounted || _ended) return;
        unawaited(_followRoom());
      }
    }
    await _web?.evaluateJavascript(
      source: 'noteLessonClock(${board.serverNow})',
    );
    if (!mounted || _ended) return;
    final presentation = board.presentation;
    final roomPayload = {
      ..._clientVersion,
      'childId': widget.childId,
      'drawMode': board.drawMode,
      'controlRevision': board.controlRevision,
      'exercises': board.exercises,
      'personalRuns': board.personalRuns,
      if (presentation != null)
        'presentation': {
          'mode': presentation.mode,
          'revision': presentation.revision,
        },
      'videos': board.videos,
      'link': _boardLink,
      'liveConnectionId': _liveConnectionId,
      'epoch': board.roomEpoch,
      'focus': board.focusRoomId,
      'lessonSessionId': board.lessonSessionId,
      'presence': board.presence,
      'participants': board.participants,
      if (board.participantIds != null) 'participantIds': board.participantIds,
      'rulerScale': board.rulerScale,
      'abacus': board.abacus,
      'abacuses': board.abacuses,
      'navigation': board.navigation,
      'pins': board.pins,
      'gen': _boardGen,
      'revision': board.sceneRevision,
      'scene': board.scene,
      'sceneGeneration': board.sceneGeneration,
      'serverNow': board.serverNow,
      'sound': board.sound,
      'title': board.title,
    };
    await _web?.evaluateJavascript(
      source: 'setChildRoom(${jsonEncode(roomPayload)})',
    );
    await _syncLessonChrome();
    _ensureBoardLive();
  }

  Future<void> _sceneRoom(String detail) async {
    final board = _board;
    if (board == null) return;
    try {
      final body = jsonDecode(detail);
      if (body is! Map) return;
      final gen = body['gen'];
      final elements = body['elements'];
      final roomId = body['roomId'];
      final epoch = body['epoch'];
      if (gen is! int || gen != _boardGen || elements is! List) return;
      if (roomId is! String ||
          epoch is! int ||
          roomId != board.focusRoomId ||
          epoch != board.roomEpoch)
        return;
      await _sendBoard({
        'elements': elements,
        'kind': 'scene',
        'roomEpoch': epoch,
        'roomId': roomId,
        'sceneGeneration': board.sceneGeneration,
      });
    } catch (_) {
      // A stroke from the previous room is not written.
    }
  }

  Future<void> _resetBoardLiveView() async {
    try {
      await _web?.evaluateJavascript(source: "window.LarnesBoard?.resetLive()");
    } catch (_) {}
  }

  void _closeBoardLive() {
    unawaited(_resetBoardLiveView());
    final old = _boardLive;
    _boardLive = null;
    _boardLiveIdentity = '';
    _livePresence = null;
    old?.stop();
  }

  Future<Map<String, dynamic>?> _boardRequest(Map<String, dynamic> body) async {
    if (widget.requestBoard != null) return widget.requestBoard!(body);
    // Never fall through from a kiosk identity to the parent's credentials.
    if (widget.fetchBoard != null) return null;
    final auth = AuthScope.of(context), invite = widget.inviteToken;
    return invite != null
        ? auth.lessonInviteGuestApi.requestBoard(token: invite, body: body)
        : auth.parentApi.requestChildBoard(childId: widget.childId, body: body);
  }

  Future<void> _observeBoardTransport(Map<String, dynamic> value) async {
    try {
      await _web?.evaluateJavascript(
        source: 'window.LarnesBoard?.observeTransport?.(${jsonEncode(value)})',
      );
    } catch (_) {
      // Transport observations are optional, including during WebView disposal.
    }
  }

  void _ensureBoardLive() {
    final board = _board;
    final connection = _liveConnectionId;
    if (!mounted ||
        _ended ||
        !_pageReady ||
        board == null ||
        connection == null) {
      return;
    }
    final identity =
        '${widget.childId}:${board.lessonSessionId}:${board.focusRoomId}:${board.roomEpoch}:${board.sceneGeneration}:$_pageGen';
    if (identity == _boardLiveIdentity) return;
    _closeBoardLive();
    _boardLiveIdentity = identity;
    late final LessonBoardLiveTransport transport;
    transport = LessonBoardLiveTransport(
      connectionId: connection,
      observe: (event) {
        if (!mounted || connection != _liveConnectionId) return;
        unawaited(
          _observeBoardTransport({
            ...event,
            'lessonSessionId': board.lessonSessionId,
            'roomId': board.focusRoomId,
          }),
        );
      },
      apiBase: Uri.parse(AppConfig.apiBaseUrl),
      isCurrent: () =>
          mounted &&
          !_ended &&
          identical(_boardLive, transport) &&
          _boardLiveIdentity == identity,
      ticket: (connectionId) async {
        final grant = await _boardRequest({
          'kind': 'live-ticket',
          'connectionId': connectionId,
          'roomId': board.focusRoomId,
          'roomEpoch': board.roomEpoch,
          'link': _boardLink,
        });
        if (grant?['accepted'] == true) {
          final scope = grant?['scope'];
          if (scope is! Map ||
              scope['lessonSessionId'] != board.lessonSessionId ||
              scope['roomId'] != board.focusRoomId ||
              scope['roomEpoch'] != board.roomEpoch ||
              scope['sceneGeneration'] != board.sceneGeneration ||
              scope['sceneIdentity'] != 'child:${widget.childId}')
            return {'accepted': false, 'reason': 'wrong-scope'};
        }
        return grant;
      },
      receive: (frame) async {
        final deliveryGeneration = transport.generation;
        final web = _web;
        if (web == null ||
            !mounted ||
            _ended ||
            !identical(_boardLive, transport))
          return 'resync';
        final raw = await web.evaluateJavascript(
          source:
              'JSON.stringify(window.LarnesBoard.receiveLive(${jsonEncode(frame)}))',
        );
        if (!mounted ||
            _ended ||
            !identical(_boardLive, transport) ||
            transport.generation != deliveryGeneration)
          return 'resync';
        final result = raw is String ? jsonDecode(raw) : raw;
        if (result is! Map) return 'resync';
        if (result['kind'] == 'snapshot') {
          if (result['lessonSessionId'] != board.lessonSessionId)
            return 'resync';
          final snapshot = result['snapshot'];
          if (snapshot is! Map) return 'resync';
          final next = LessonChildBoard.fromLiveSnapshot(
            Map<String, dynamic>.from(snapshot),
            board.lessonSessionId,
            presence: _livePresence,
          );
          if (next == null) return 'resync';
          _invalidateBoardCache();
          await _applyBoard(next);
          if (!mounted || _ended || !identical(_boardLive, transport))
            return 'resync';
          await web.evaluateJavascript(
            source: 'window.LarnesBoard.activateLive()',
          );
          return 'snapshot';
        }
        if (result['kind'] == 'presence' && result['payload'] is Map)
          _livePresence = Map<String, dynamic>.from(result['payload'] as Map);
        return result['kind'] as String? ?? 'resync';
      },
      changed: (active) {
        if (!mounted || _ended || !identical(_boardLive, transport)) return;
        if (active) {
          _boardTimer?.cancel();
          _boardTimer = null;
          _invalidateBoardCache();
        } else {
          _invalidateBoardCache();
          unawaited(_resetBoardLiveView());
          _watchBoard();
        }
      },
    );
    _boardLive = transport;
    transport.start();
  }

  Future<Map<String, dynamic>> _boardLiveMessage(List<dynamic> args) async {
    final board = _board, live = _boardLive;
    if (!mounted ||
        _ended ||
        board == null ||
        live == null ||
        args.isEmpty ||
        args.first is! Map)
      return {'accepted': false};
    final body = Map<String, dynamic>.from(args.first as Map);
    if (body['gen'] != _boardGen ||
        body['roomId'] != board.focusRoomId ||
        body['epoch'] != board.roomEpoch)
      return {'accepted': false};
    if (body['reset'] == true) {
      live.reconnect();
      return {'accepted': false};
    }
    final samples = body['samples'];
    return {'accepted': samples is List && await live.sendSamples(samples)};
  }

  void _tryStart() {
    if (_ended || !mounted) return;
    final web = _web;
    final pass = _pass;
    final html = _html;
    final domain = pass?.domain ?? _movingDomain;
    if (web == null ||
        (widget.mediaEnabled && !_boardWorkspace && domain.isEmpty) ||
        html == null ||
        _starting) {
      return;
    }

    _starting = true;
    _pageReady = false;
    _closeBoardLive();
    _awaitingPage = true;
    _invalidateBoardCache();
    _pageGen += 1;
    // Keep the durable writer link stable. Presence belongs to this page.
    _liveConnectionId = const Uuid().v4();
    _closeBoardVideo();
    web.loadData(
      data: html,
      mimeType: 'text/html',
      encoding: 'utf-8',
      baseUrl: WebUri(
        _boardWorkspace || !widget.mediaEnabled
            ? AppConfig.apiBaseUrl
            : 'https://$domain/',
      ),
    );
  }

  Future<void> _installBoard() async {
    final web = _web;
    final pageGen = _pageGen;
    if (web == null) {
      return;
    }
    final mediaSource = await rootBundle.loadString(
      'assets/call/lesson-media-command.js',
    );
    if (!mounted || _web != web || _pageGen != pageGen) return;
    await web.evaluateJavascript(source: mediaSource);
    final source = await rootBundle.loadString('assets/call/larnes-board.js');
    if (!mounted || _web != web || _pageGen != pageGen) {
      return;
    }
    const size = 240000;
    var start = 0;
    while (start < source.length) {
      if (!mounted || _web != web || _pageGen != pageGen) {
        return;
      }
      var end = start + size < source.length ? start + size : source.length;
      if (end < source.length &&
          source.codeUnitAt(end - 1) >= 0xD800 &&
          source.codeUnitAt(end - 1) <= 0xDBFF) {
        end -= 1;
      }
      final last = end == source.length;
      final part = jsonEncode(source.substring(start, end));
      await web.evaluateJavascript(
        source: 'installBoard($part,${last ? 'true' : 'false'})',
      );
      start = end;
    }
  }

  Future<void> _join() async {
    final web = _web;
    final pass = _pass;
    if (_ended ||
        !_mediaWanted ||
        web == null ||
        pass == null ||
        _joined ||
        (_boardWorkspace && !_pageReady)) {
      return;
    }

    _joined = true;
    await _syncPage();
    await web.evaluateJavascript(
      source: 'join(${jsonEncode(pass.toStageJson())})',
    );
  }

  Future<void> _syncPage() async {
    final web = _web;
    if (web == null || !mounted) {
      return;
    }
    final l10n = context.l10n;
    final labels = jsonEncode({
      'cameraOff': l10n.parentLiveLessonCameraOffCaption,
      'locale': Localizations.localeOf(context).languageCode,
      'online': l10n.parentLiveLessonOnline,
      'you': l10n.parentLiveLessonYou,
      'board': {
        'presenceTeacher': l10n.parentLiveLessonBoardPresenceTeacher,
        'presenceParticipant': l10n.parentLiveLessonBoardPresenceParticipant,
      },
      // Pictures load from the site; only the parent's own sign-in may upload one.
      'boardImages': {
        'base': boardImageBase(),
        'upload': _boardWorkspace ? widget.messenger != null : _parentSession,
        'private': _boardWorkspace,
      },
    });
    await web.evaluateJavascript(source: 'setLabels($labels)');
    await web.evaluateJavascript(source: 'setBand(${widget.trainerOpen})');
    await _syncLessonChrome();
  }

  Future<Map<String, String>> _lessonImage(
    List<dynamic> args,
    bool upload,
  ) async {
    final scope = widget.messenger, board = _board;
    if (scope == null ||
        board == null ||
        args.isEmpty ||
        args.first is! Map ||
        !mounted ||
        _ended)
      return {'code': 'forbidden'};
    final input = args.first as Map, gen = _boardGen;
    if (input['gen'] != gen ||
        input['roomId'] != board.focusRoomId ||
        input['roomEpoch'] != board.roomEpoch ||
        scope.lessonSessionId != board.lessonSessionId)
      return {'code': 'forbidden'};
    final headers = await scope.authorization();
    if (!mounted ||
        _ended ||
        gen != _boardGen ||
        widget.messenger?.sessionKey != scope.sessionKey)
      return {'code': 'forbidden'};
    final frozen = MessengerScope(
      authorization: () async => headers,
      credential: scope.credential,
      intent: scope.intent,
      lessonSessionId: scope.lessonSessionId,
      ownerKey: scope.ownerKey,
      admissionId: scope.admissionId,
      childId: scope.childId,
    );
    final result = await lessonBoardImageFromPage(
      scope: frozen,
      roomId: board.focusRoomId,
      input: input,
      upload: upload,
    );
    if (!mounted ||
        _ended ||
        gen != _boardGen ||
        widget.messenger?.sessionKey != scope.sessionKey)
      return {'code': 'forbidden'};
    return result;
  }

  void _closeBoardVideo() {
    final previous = _boardVideo;
    _boardVideo = null;
    _boardVideoIdentity = '';
    if (previous != null) unawaited(previous.close());
  }

  /// The bridge accepts only the current lesson/room; neither a page-supplied URL
  /// nor a cookie/token is returned to JavaScript.
  Future<Map<String, dynamic>> _lessonVideo(List<dynamic> args) async {
    // The current mobile release targets Android. WKWebView does not reliably
    // allow loopback media from HTTPS; keep its global policy intact.
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return {'code': 'unavailable'};
    }
    final scope = widget.messenger, board = _board;
    if (!mounted ||
        _ended ||
        scope == null ||
        board == null ||
        args.isEmpty ||
        args.first is! Map) {
      return {'code': 'forbidden'};
    }
    final input = args.first as Map;
    if (input['gen'] != _boardGen ||
        input['roomId'] != board.focusRoomId ||
        input['roomEpoch'] != board.roomEpoch ||
        input['lessonSessionId'] != board.lessonSessionId ||
        scope.lessonSessionId != board.lessonSessionId) {
      return {'code': 'forbidden'};
    }
    final page = _pageGen;
    final identity =
        '${scope.sessionKey}:$page:${board.focusRoomId}:${board.roomEpoch}';
    bool current() =>
        mounted &&
        !_ended &&
        _pageGen == page &&
        widget.messenger?.sessionKey == scope.sessionKey &&
        _board?.lessonSessionId == board.lessonSessionId &&
        _board?.focusRoomId == board.focusRoomId &&
        _board?.roomEpoch == board.roomEpoch;
    if (_boardVideoIdentity != identity) {
      _closeBoardVideo();
      _boardVideoIdentity = identity;
      try {
        _boardVideo = LessonBoardVideoTransport(
          apiBase: Uri.parse(AppConfig.apiBaseUrl),
          lessonSessionId: board.lessonSessionId,
          childId: widget.childId,
          roomId: board.focusRoomId,
          authorization: scope.authorization,
          isCurrent: current,
        );
      } catch (_) {
        return {'code': 'unavailable'};
      }
    }
    final transport = _boardVideo;
    if (transport == null || !current()) return {'code': 'forbidden'};
    try {
      if (input['operation'] == 'source' && input['assetId'] is String) {
        final source = await transport.source(input['assetId'] as String);
        return current() ? {'url': source} : {'code': 'forbidden'};
      }
      if (input['operation'] == 'playback' &&
          {'GET', 'POST'}.contains(input['method'])) {
        final body = input['body'];
        if (body != null && body is! Map) return {'code': 'invalid'};
        return await transport.playback(
          input['method'] as String,
          body is Map ? Map<String, dynamic>.from(body) : null,
        );
      }
      return {'code': 'invalid'};
    } on StateError catch (error) {
      return {
        'code': current() && error.message != 'video_forbidden'
            ? 'unavailable'
            : 'forbidden',
      };
    } catch (_) {
      return {'code': current() ? 'unavailable' : 'forbidden'};
    }
  }

  Future<void> _syncLessonChrome() async {
    final web = _web;
    if (web == null || !_boardWorkspace || !mounted || _ended) return;
    final l10n = context.l10n;
    String? deviceNote(String? note, bool video) => note == null
        ? null
        : video
        ? note == 'denied'
              ? l10n.parentLiveLessonCameraDenied
              : note == 'missing'
              ? l10n.parentLiveLessonCameraMissing
              : l10n.parentLiveLessonCameraAskAgain
        : note == 'denied'
        ? l10n.parentLiveLessonMicDenied
        : note == 'missing'
        ? l10n.parentLiveLessonMicMissing
        : l10n.parentLiveLessonMicAskAgain;
    final state = {
      'callReady': _desk != null ? _desk!.media != null : widget.mediaEnabled,
      'videoOn': _desk?.requested('video') ?? _cameraOn,
      'audioOn': _desk?.requested('audio') ?? _micOn,
      'connected': _inRoom,
      'chat': widget.messenger != null,
      'chatLabel': l10n.messengerOpen,
      'messengerOpen': _messengerOpen,
      'messageSoundEnabled': NativeMessageSound.enabled.value,
      'messenger': widget.messenger == null
          ? null
          : {
              'identity': _messengerBridgeIdentity,
              'lessonSessionId': widget.messenger!.lessonSessionId,
              'childId': widget.messenger!.childId ?? widget.childId,
              'credential': widget.messenger!.credential.name,
              'intent': widget.messenger!.intent.name,
            },
      'unread': _messengerOpen ? 0 : _messenger?.unread ?? 0,
      'noticeInbox': _messenger?.gateway is MessengerApi
          ? (_messenger!.gateway as MessengerApi).noticeInbox(_messenger!.scope)
          : null,
      'retry': _link == _LessonCallLink.lost || _link == _LessonCallLink.failed,
      'hearBlocked': _hearBlocked,
      'retryLabel': l10n.parentLiveLessonLinkRetry,
      'note': [
        if (_link == _LessonCallLink.failed) l10n.parentLiveLessonCallFailed,
        if (_link == _LessonCallLink.lost) l10n.parentLiveLessonLinkLost,
        if (_link == _LessonCallLink.reconnecting)
          l10n.parentLiveLessonLinkReconnecting,
        deviceNote(_cameraNote, true),
        deviceNote(_micNote, false),
      ].whereType<String>().join(' '),
    };
    try {
      await web.evaluateJavascript(
        source:
            'if(window.LarnesBoard?.setChrome)window.LarnesBoard.setChrome(${jsonEncode(state)})',
      );
    } catch (_) {
      /* Page may be closing. */
    }
  }

  void _watchRoster(String endpointId) {
    if (endpointId.isEmpty) {
      return;
    }
    _endpointId = endpointId;
    _roster ??= Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_claimRoster());
    });
    unawaited(_claimRoster());
  }

  Future<void> _claimRoster() async {
    final endpointId = _endpointId;
    final web = _web;
    final callGen = _callGen;
    final claimScope = '$callGen:$endpointId';
    if (endpointId == null ||
        endpointId.isEmpty ||
        web == null ||
        _claimingScope == claimScope ||
        !mounted) {
      return;
    }

    _claimingScope = claimScope;
    final locale = Localizations.localeOf(context).languageCode;
    final claim = widget.claimRoster;
    final roundTrip = Stopwatch()..start();
    try {
      final teachers = claim != null
          ? await claim(
              endpointId: endpointId,
              locale: locale,
              assignment: _desk?.media?.assignment,
            )
          : widget.inviteToken == null
          ? await AuthScope.of(context).parentApi.claimLessonCallRoster(
              childId: widget.childId,
              endpointId: endpointId,
              locale: locale,
            )
          : await AuthScope.of(
              context,
            ).lessonInviteGuestApi.claimLessonCallRoster(
              token: widget.inviteToken!,
              endpointId: endpointId,
              locale: locale,
            );
      if (!mounted ||
          _web != web ||
          _endpointId != endpointId ||
          _callGen != callGen) {
        return;
      }
      await web.evaluateJavascript(
        source:
            'setBoardRoster(${jsonEncode(teachers.toBoardJson())}, ${jsonEncode(endpointId)}, ${roundTrip.elapsedMilliseconds});'
            'setTeachers(${jsonEncode(teachers.ids)}, ${jsonEncode(teachers.primary)}, ${jsonEncode(teachers.mediaControllers)}, ${jsonEncode(teachers.observers)}, ${jsonEncode(teachers.roomAudio)})',
      );
    } on ParentApiException catch (error) {
      if (!mounted ||
          _web != web ||
          _endpointId != endpointId ||
          _callGen != callGen) {
        return;
      }
      await web.evaluateJavascript(
        source: 'setBoardRoster(null, ${jsonEncode(endpointId)})',
      );
      _stopRoster(error.code);
    } on KioskApiException catch (error) {
      if (!mounted ||
          _web != web ||
          _endpointId != endpointId ||
          _callGen != callGen) {
        return;
      }
      await web.evaluateJavascript(
        source: 'setBoardRoster(null, ${jsonEncode(endpointId)})',
      );
      _stopRoster(error.code);
    } finally {
      if (_claimingScope == claimScope) _claimingScope = null;
    }
  }

  void _retireCall() {
    _callGen += 1;
    _endpointId = null;
    _cameraSeq += 1;
    _micSeq += 1;
    _inRoom = false;
    _cameraOn = false;
    _micOn = false;
    _cameraLive = false;
    _micLive = false;
    _hearBlocked = false;
    _hearBusy = false;
  }

  Future<void> _stopSession({bool keepLocalTracks = false}) async {
    try {
      final stopScript = _boardWorkspace ? 'pauseMedia()' : 'dropSession()';
      await _web?.evaluateJavascript(
        source: keepLocalTracks ? 'holdRoom(false)' : stopScript,
      );
    } catch (_) {}
  }

  bool _deviceWishCurrent(bool video, int seq, int callGen) {
    return mounted &&
        seq == (video ? _cameraSeq : _micSeq) &&
        callGen == _callGen &&
        _inRoom &&
        _link != _LessonCallLink.closed;
  }

  Future<Map<String, Object>> _teacherMediaPermission(
    List<dynamic> args,
  ) async {
    final input = args.isNotEmpty ? args.first : null;
    if (input is! Map ||
        (input['device'] != 'video' && input['device'] != 'audio') ||
        input['muted'] is! bool ||
        input['commandId'] is! String ||
        !_mediaWanted ||
        !_inRoom ||
        !mounted ||
        _ended) {
      return const {'ok': false, 'reason': 'disconnected'};
    }
    final video = input['device'] == 'video';
    final seq = video ? ++_cameraSeq : ++_micSeq;
    final callGen = _callGen;
    if (input['muted'] == true) return const {'ok': true};
    final desk = _desk;
    if (desk != null &&
        (!desk.requested(video ? 'video' : 'audio') ||
            (video ? desk.media?.video != true : desk.media?.audio != true))) {
      return const {'ok': false, 'reason': 'route-locked'};
    }
    final permission = video ? Permission.camera : Permission.microphone;
    final granted = (await permission.request()).isGranted;
    if (!_deviceWishCurrent(video, seq, callGen) || !_mediaWanted || _ended) {
      return const {'ok': false, 'reason': 'superseded'};
    }
    return granted
        ? const {'ok': true}
        : const {'ok': false, 'reason': 'denied'};
  }

  Future<void> _setDeviceWish(String device, bool muted) async {
    if (!_mediaWanted) return;
    final video = device == 'video';
    final seq = video ? ++_cameraSeq : ++_micSeq;
    final callGen = _callGen;
    await _web?.evaluateJavascript(
      source: 'cancelTeacherMedia(${jsonEncode(device)})',
    );
    if (!_deviceWishCurrent(video, seq, callGen)) return;
    final expectedMedia = _desk?.media;
    setState(() {
      if (video) {
        _cameraNote = null;
        _cameraOn = !muted;
      } else {
        _micNote = null;
        _micOn = !muted;
      }
    });
    if (!muted) {
      final permission = video ? Permission.camera : Permission.microphone;
      final granted = (await permission.request()).isGranted;
      if (!_deviceWishCurrent(video, seq, callGen)) {
        return;
      }
      final cameraGranted = video ? granted : await Permission.camera.isGranted;
      final micGranted = video
          ? await Permission.microphone.isGranted
          : granted;
      await _web?.evaluateJavascript(
        source: 'allowDevices($cameraGranted, $micGranted)',
      );
      if (!granted) {
        setState(() {
          if (video) {
            _cameraOn = false;
            _cameraNote = 'denied';
          } else {
            _micOn = false;
            _micNote = 'denied';
          }
        });
        if (_desk != null)
          unawaited(
            _desk!.report(
              failedDevice: device,
              error: 'denied',
              expected: expectedMedia,
            ),
          );
        if (!_deviceWishCurrent(video, seq, callGen)) {
          return;
        }
        await _web?.evaluateJavascript(
          source: 'setDevice(${jsonEncode(device)}, true)',
        );
        return;
      }
    }
    if (!_deviceWishCurrent(video, seq, callGen)) {
      return;
    }
    await _web?.evaluateJavascript(
      source: 'setDevice(${jsonEncode(device)}, $muted)',
    );
  }

  Future<void> _applyTeacherMedia(String device, bool muted) async {
    if ((device != 'video' && device != 'audio') || !_inRoom) {
      return;
    }
    await _setDeviceWish(device, muted);
  }

  Future<void> _toggleCamera() async {
    if (_desk != null) {
      await _desk!.change('video', !_desk!.requested('video'));
      return;
    }
    if (!_inRoom) {
      return;
    }
    await _setDeviceWish('video', _cameraOn);
  }

  Future<void> _toggleMic() async {
    if (_desk != null) {
      await _desk!.change('audio', !_desk!.requested('audio'));
      return;
    }
    if (!_inRoom) {
      return;
    }
    await _setDeviceWish('audio', _micOn);
  }

  Future<void> _resumeHear() async {
    final web = _web;
    if (web == null || !_hearBlocked || _hearBusy) return;
    final generation = _callGen;
    setState(() => _hearBusy = true);
    try {
      await web.callAsyncJavaScript(functionBody: 'await resumeHear();');
    } catch (_) {
      // The WebView reports whether playback recovered.
    } finally {
      if (mounted && generation == _callGen) {
        setState(() => _hearBusy = false);
      }
    }
  }

  Future<void> _rejoin() async {
    if (_desk != null) {
      await _desk!.refresh();
      _deskAttempt = -1;
      _onDeskMedia();
      return;
    }
    if (_link == _LessonCallLink.closed) {
      return;
    }
    setState(() => _link = _LessonCallLink.reconnecting);
    await _renewPass();
  }

  Future<void> endCall() {
    return _ending ??= _endCall();
  }

  Future<void> _endCall() async {
    if (_ended) {
      return;
    }
    _ended = true;
    _closeBoardLive();
    _closeBoardVideo();
    _retireCall();
    _boardGen++;
    _pageGen++;
    _roster?.cancel();
    _soundTimer?.cancel();
    _boardTimer?.cancel();
    _chromeTimer?.cancel();
    _desk?.removeListener(_onDeskMedia);
    _desk?.dispose();
    _desk = null;
    _messenger?.pause();
    final web = _web;
    if (web == null) {
      return;
    }
    final left = Completer<void>();
    _left = left;
    try {
      await web.evaluateJavascript(source: 'leave()');
    } catch (_) {
      if (!left.isCompleted) {
        left.complete();
      }
      return;
    }
    try {
      await left.future.timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  Future<Map<String, dynamic>> _requestBoardExercise(List<dynamic> args) async {
    final board = _board;
    if (!mounted ||
        _ended ||
        board == null ||
        args.isEmpty ||
        args.first is! Map)
      return {'accepted': false};
    final request = Map<String, dynamic>.from(args.first as Map);
    if (request['body'] is! Map) return {'accepted': false};
    final body = Map<String, dynamic>.from(request['body'] as Map);
    if (body['kind'] == 'scene') {
      if (body['lessonSessionId'] != board.lessonSessionId) {
        return {'accepted': false, 'reason': 'inactive'};
      }
      if (request['roomId'] != board.focusRoomId ||
          body['roomId'] != board.focusRoomId ||
          body['roomEpoch'] != board.roomEpoch) {
        return {'accepted': false, 'reason': 'wrong-room'};
      }
    }
    if (request['gen'] != _boardGen || request['roomId'] != board.focusRoomId)
      return {'accepted': false};
    if (!{
      'audio',
      'field',
      'command',
      'preview',
      'presence',
      'ready',
      'scene',
      'abacus',
      'personal',
    }.contains(body['kind']))
      return {'accepted': false};
    if (body['kind'] == 'abacus' &&
        (body['roomId'] != board.focusRoomId ||
            body['roomEpoch'] != board.roomEpoch ||
            body['lessonSessionId'] != board.lessonSessionId))
      return {'accepted': false};
    if (body['kind'] == 'presence' &&
        (body['roomId'] != board.focusRoomId ||
            body['roomEpoch'] != board.roomEpoch))
      return {'accepted': false};
    if (body['kind'] == 'ready') body['link'] = _boardLink;
    if (body['kind'] == 'personal') body['writer'] = _boardLink;
    return await _boardRequest(body) ??
        {
          'accepted': false,
          if (body['kind'] == 'abacus' || body['kind'] == 'presence')
            'reason': 'unavailable',
        };
  }

  Future<Map<String, dynamic>> _lessonMessenger(List<dynamic> args) async {
    final scope = widget.messenger;
    if (scope == null ||
        !mounted ||
        _ended ||
        args.isEmpty ||
        args.first is! Map)
      return {'error': 'forbidden'};
    final input = Map<String, dynamic>.from(args.first as Map),
        identity = _messengerBridgeIdentity;
    if (input['identity'] != identity) return {'error': 'forbidden'};
    if (input['operation'] == 'sound' && input['enabled'] is bool) {
      NativeMessageSound.setEnabled(input['enabled'] as bool);
      return {'ok': true};
    }
    final headers = await scope.authorization();
    if (!mounted || _ended || identity != _messengerBridgeIdentity)
      return {'error': 'forbidden'};
    final frozen = MessengerScope(
      authorization: () async => headers,
      credential: scope.credential,
      intent: scope.intent,
      lessonSessionId: scope.lessonSessionId,
      ownerKey: scope.ownerKey,
      admissionId: scope.admissionId,
      childId: scope.childId,
    );
    if (input['operation'] == 'open-file') {
      final id = input['id'];
      if (id is! String || !RegExp(r'^[a-zA-Z0-9-]{8,80}$').hasMatch(id))
        return {'error': 'file'};
      await _messenger?.openFile(id);
      return {'ok': true};
    }
    final result = await _workspaceMessengerApi.webview(frozen, input);
    if (!mounted || _ended || identity != _messengerBridgeIdentity)
      return {'error': 'forbidden'};
    return result;
  }

  void _onBridge(List<dynamic> args) {
    if (args.isEmpty || args.first is! Map) {
      return;
    }

    final message = Map<String, dynamic>.from(args.first as Map);
    final kind = message['kind'];
    if (kind == 'left') {
      final left = _left;
      if (left != null && !left.isCompleted) {
        left.complete();
      }
    }
    if (!mounted || _ended) {
      return;
    }
    final detail = message['detail'];
    if (kind == 'workspace-action') {
      switch (detail) {
        case 'video':
          _toggleCamera();
        case 'audio':
          _toggleMic();
        case 'chat':
          _toggleChat();
        case 'leave':
          unawaited(_leaveFromDock());
        case 'hear':
          unawaited(_resumeHear());
        case 'retry-call':
          unawaited(_rejoin());
        case 'restore':
          if (_hearBlocked) {
            _resumeHear();
          } else {
            _rejoin();
          }
      }
      unawaited(_syncLessonChrome());
      return;
    }
    if (kind == 'room-scene' && detail is String) {
      unawaited(_sceneRoom(detail));
      return;
    }
    final block = detail is String && detail.isNotEmpty ? detail : 'failed';
    var stopSession = false;
    var openDevices = false;
    setState(() {
      switch (kind) {
        case 'board-widgets':
          _boardWidgets = true;
          _boardAudioReady = detail is String && detail.isNotEmpty
              ? detail
              : 'not-started';
        case 'joined':
          _inRoom = true;
          _link = _LessonCallLink.none;
          openDevices = widget.captureOnJoin && !_hasJoinedMedia;
          _hasJoinedMedia = true;
          if (_desk != null) {
            unawaited(_applyDeskDevices());
          }
        case 'endpoint':
          if (detail is String) {
            _watchRoster(detail);
          }
        case 'teacher-media':
          if (detail is String) {
            final parts = detail.split(':');
            if (parts.length == 2) {
              unawaited(_applyTeacherMedia(parts[0], parts[1] == '1'));
            }
          }
        case 'camera-on':
          _cameraOn = true;
          _cameraLive = true;
          _cameraNote = null;
        case 'camera-off':
          _cameraOn = false;
          _cameraLive = false;
        case 'camera-failed':
          _cameraOn = false;
          _cameraLive = false;
          _cameraNote = block;
          if (_desk != null)
            unawaited(_desk!.report(failedDevice: 'video', error: block));
        case 'mic-on':
          _micOn = true;
          _micLive = true;
          _micNote = null;
        case 'mic-off':
          _micOn = false;
          _micLive = false;
        case 'mic-failed':
          _micOn = false;
          _micLive = false;
          _micNote = block;
          if (_desk != null)
            unawaited(_desk!.report(failedDevice: 'audio', error: block));
        case 'hear-blocked':
          _hearBlocked = true;
        case 'hear-on':
          _hearBlocked = false;
        case 'renew':
          if (_link != _LessonCallLink.closed) {
            unawaited(_renewPass());
          }
        case 'closed':
          _retireCall();
          _link = _boardWorkspace
              ? _LessonCallLink.failed
              : _LessonCallLink.closed;
          stopSession = true;
        case 'mode':
          if (detail == 'grid' || detail == 'talk' || detail == 'workflow') {
            _mode = detail;
            if (_mode != 'workflow') {
              _chromeOpen = false;
              _chromeTimer?.cancel();
            }
          }
        case 'link':
          if (_link == _LessonCallLink.closed) {
            break;
          }
          if (detail == 'reconnecting') {
            _link = _LessonCallLink.reconnecting;
          } else if (detail == 'lost') {
            _inRoom = false;
            _link = _LessonCallLink.lost;
          } else if (detail == 'room') {
            _link = _LessonCallLink.none;
          }
        case 'lost':
          _inRoom = false;
          _link = _LessonCallLink.lost;
        case 'failed':
          _inRoom = false;
          _link = _LessonCallLink.failed;
          if (_desk != null)
            unawaited(_desk!.report(failedDevice: 'call', error: 'failed'));
      }
    });
    if (stopSession) {
      unawaited(_stopSession());
    }
    unawaited(_syncLessonChrome());
    if (_desk != null &&
        _inRoom &&
        (kind == 'camera-on' ||
            kind == 'mic-on' ||
            kind == 'camera-off' ||
            kind == 'mic-off')) {
      unawaited(
        _desk!.report(
          joined:
              (!_desk!.requested('video') || _cameraLive) &&
              (!_desk!.requested('audio') || _micLive),
        ),
      );
    }
    if (openDevices) {
      unawaited(_setDeviceWish('video', false));
      unawaited(_setDeviceWish('audio', false));
    }
  }

  @override
  void didUpdateWidget(covariant LessonCallStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.childId != widget.childId ||
        oldWidget.lessonSessionId != widget.lessonSessionId ||
        oldWidget.inviteToken != widget.inviteToken) {
      _invalidateBoardCache();
    }
    if (oldWidget.handle != widget.handle) {
      oldWidget.handle?.detach(endCall);
      widget.handle?.attach(endCall);
    }
    if (oldWidget.messenger?.sessionKey != widget.messenger?.sessionKey) {
      _closeBoardVideo();
      _messengerBridgeEpoch++;
      if (oldWidget.messenger != null)
        _workspaceMessengerApi.cancelScope(oldWidget.messenger!);
      _attachMessenger();
    }
    if (oldWidget.trainerOpen == widget.trainerOpen) {
      return;
    }
    if (widget.trainerOpen || _mode != 'workflow') {
      _chromeTimer?.cancel();
      _chromeOpen = false;
    }
    unawaited(_syncPage());
  }

  @override
  void dispose() {
    _closeBoardLive();
    _closeBoardVideo();
    NativeMessageSound.enabled.removeListener(_onMessenger);
    if (widget.messenger != null)
      _workspaceMessengerApi.cancelScope(widget.messenger!);
    _callGen += 1;
    _pageGen += 1;
    _cameraSeq += 1;
    _micSeq += 1;
    WidgetsBinding.instance.removeObserver(this);
    _roster?.cancel();
    _soundTimer?.cancel();
    _boardTimer?.cancel();
    _chromeTimer?.cancel();
    _desk?.removeListener(_onDeskMedia);
    _desk?.dispose();
    widget.handle?.detach(endCall);
    _messenger?.removeListener(_onMessenger);
    _messenger?.pause();
    if (!_ended) {
      _web?.evaluateJavascript(source: 'leave()');
    }
    super.dispose();
  }

  Widget _callSurface() {
    if (widget.mediaEnabled && !_boardWorkspace && _pass == null && !_holding) {
      return ColoredBox(
        color: const Color(0xFF111111),
        child: Center(
          child: _loading
              ? const CircularProgressIndicator()
              : const SizedBox.shrink(),
        ),
      );
    }

    return InAppWebView(
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        mediaPlaybackRequiresUserGesture: false,
        allowsInlineMediaPlayback: true,
        iframeAllow: 'camera; microphone',
        supportZoom: false,
      ),
      onWebViewCreated: (controller) {
        _web = controller;
        controller.addJavaScriptHandler(
          handlerName: 'lessonMessenger',
          callback: _lessonMessenger,
        );
        controller.addJavaScriptHandler(
          handlerName: 'lessonCall',
          callback: _onBridge,
        );
        controller.addJavaScriptHandler(
          handlerName: 'lessonMediaPermission',
          callback: _teacherMediaPermission,
        );
        controller.addJavaScriptHandler(
          handlerName: 'boardExercise',
          callback: _requestBoardExercise,
        );
        controller.addJavaScriptHandler(
          handlerName: 'boardLive',
          callback: _boardLiveMessage,
        );
        controller.addJavaScriptHandler(
          handlerName: 'boardImage',
          callback: (args) => _boardWorkspace
              ? _lessonImage(args, true)
              : _parentSession
              ? uploadBoardImageFromPage(AuthScope.of(context).parentApi, args)
              : Future.value(const {'code': 'forbidden'}),
        );
        controller.addJavaScriptHandler(
          handlerName: 'boardImageData',
          callback: (args) => _lessonImage(args, false),
        );
        controller.addJavaScriptHandler(
          handlerName: 'boardVideo',
          callback: _lessonVideo,
        );
        _tryStart();
      },
      onLoadStop: (controller, url) async {
        if (_ended || !_awaitingPage || _joined) {
          return;
        }
        _awaitingPage = false;
        try {
          await _installBoard();
        } catch (_) {
          // Доска не встала. Звонок всё равно открывается.
        }
        if (!mounted || _ended) {
          return;
        }
        if (_boardWorkspace || !widget.mediaEnabled) {
          await _syncPage();
          await controller.evaluateJavascript(
            source:
                'openWorkspace(${jsonEncode({'workspaceFormat': _boardWorkspace ? 'board' : widget.workspaceFormat})})',
          );
          _invalidateBoardCache();
          await _pullBoard();
          _pageReady = true;
          _ensureBoardLive();
          _onDeskMedia();
          if (widget.mediaEnabled) await _join();
          return;
        }
        if (_holding && _pass == null) {
          await controller.evaluateJavascript(source: 'holdRoom()');
          return;
        }
        await _join();
      },
      onPermissionRequest: (controller, request) async {
        final resources = request.resources;
        final capture = {
          PermissionResourceType.CAMERA,
          PermissionResourceType.MICROPHONE,
          PermissionResourceType.CAMERA_AND_MICROPHONE,
        };
        if (resources.isEmpty ||
            !_mediaWanted ||
            resources.any((type) => !capture.contains(type))) {
          return PermissionResponse(
            resources: resources,
            action: PermissionResponseAction.DENY,
          );
        }
        final desk = _desk;
        if (desk != null) {
          final camera = desk.requested('video') && desk.media?.video == true;
          final mic = desk.requested('audio') && desk.media?.audio == true;
          if (resources.any(
            (type) =>
                (type == PermissionResourceType.CAMERA && !camera) ||
                (type == PermissionResourceType.MICROPHONE && !mic) ||
                (type == PermissionResourceType.CAMERA_AND_MICROPHONE &&
                    (!camera || !mic)),
          )) {
            return PermissionResponse(
              resources: resources,
              action: PermissionResponseAction.DENY,
            );
          }
        }
        return PermissionResponse(
          resources: resources,
          action: PermissionResponseAction.GRANT,
        );
      },
    );
  }

  void _keepChrome() {
    if (_mode != 'workflow' || !_chromeOpen) {
      return;
    }
    _chromeTimer?.cancel();
    _chromeTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _chromeOpen = false);
      }
    });
  }

  void _toggleChrome() {
    if (_hearBlocked) {
      unawaited(_resumeHear());
      return;
    }
    if (_chromeOpen) {
      _chromeTimer?.cancel();
      setState(() => _chromeOpen = false);
      return;
    }
    setState(() => _chromeOpen = true);
    _keepChrome();
  }

  Future<void> _leaveFromDock() async {
    if (_leavingDesk || _ended) return;
    final confirm = widget.leaveLesson;
    if (confirm != null) {
      setState(() {
        _leavingDesk = true;
        _leaveFailed = false;
      });
      bool released;
      try {
        released = await confirm();
      } catch (_) {
        released = false;
      }
      if (!mounted) return;
      if (!released) {
        setState(() {
          _leavingDesk = false;
          _leaveFailed = true;
        });
        return;
      }
    }
    await endCall();
    if (!mounted) {
      return;
    }
    widget.onLeave();
  }

  void _attachMessenger() {
    _messengerOpen = false;
    _messenger?.removeListener(_onMessenger);
    _messenger?.pause();
    final scope = widget.messenger;
    if (scope == null || !scope.canOpen) {
      _messenger = null;
      _messengerOpen = false;
      return;
    }
    _messenger = MessengerRooms.retain(scope);
    _messenger!.addListener(_onMessenger);
    _messenger!.setVisible(_messengerOpen);
  }

  void _onMessenger() {
    if (mounted) setState(() {});
    unawaited(_syncLessonChrome());
  }

  void _toggleChat() {
    final room = _messenger;
    if (room == null) return;
    setState(() => _messengerOpen = !_messengerOpen);
    room.setVisible(_messengerOpen);
    if (_boardWorkspace) room.setVisible(false);
    unawaited(_syncLessonChrome());
  }

  Widget _chatButton() {
    final room = _messenger;
    final unread = _messengerOpen ? 0 : room?.unread ?? 0;
    final label = context.l10n.messengerOpen;
    return _ChatButton(label: label, unread: unread, onPressed: _toggleChat);
  }

  Widget _dock({required bool showChat}) {
    return LessonCallDock(
      audioOn: _desk?.requested('audio') ?? _micOn,
      callReady: _desk != null ? _desk!.media != null : _inRoom,
      cameraNote: _cameraNote,
      canRetry: _link != _LessonCallLink.closed,
      closed: _link == _LessonCallLink.closed,
      connectFailed: _link == _LessonCallLink.failed,
      hearBlocked: _hearBlocked,
      hearBusy: _hearBusy,
      lost: _link == _LessonCallLink.lost,
      reconnecting: _link == _LessonCallLink.reconnecting,
      micNote: _micNote,
      videoOn: _desk?.requested('video') ?? _cameraOn,
      onHear: () {
        _keepChrome();
        _resumeHear();
      },
      onLeave: () {
        unawaited(_leaveFromDock());
      },
      onRetry: () {
        _keepChrome();
        _rejoin();
      },
      onToggleAudio: () {
        _keepChrome();
        _toggleMic();
      },
      onToggleVideo: () {
        _keepChrome();
        _toggleCamera();
      },
      onChat: showChat ? _toggleChat : null,
      unread: _messengerOpen ? 0 : _messenger?.unread ?? 0,
    );
  }

  Widget _linkButton() {
    final l10n = context.l10n;
    if (_hearBlocked) {
      return LessonHearButton(busy: _hearBusy, onPressed: _resumeHear);
    }
    final label = _chromeOpen
        ? l10n.parentLiveLessonCallHide
        : l10n.parentLiveLessonCallShow;
    return Tooltip(
      message: l10n.parentLiveLessonCall,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: ParentColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: ParentColors.line),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _toggleChrome,
            child: SizedBox(
              width: 48,
              height: 48,
              child: const Icon(
                Icons.call,
                color: ParentColors.ink,
                size: 24,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trainer = widget.trainerOpen && widget.body != null;
    final boardFormat = _boardWorkspace;
    final board = boardFormat || (_mode == 'workflow' && !trainer);
    final handle = !boardFormat && (board || trainer);

    return Column(
      children: [
        if (_leaveFailed)
          Text(
            context.l10n.parentLiveLessonLeaveFailed,
            style: const TextStyle(color: Colors.red),
          ),
        Flexible(
          child: Stack(
            children: [
              Positioned.fill(
                child: MetaData(
                  metaData: _boardWidgets ? _boardAudioReady : '',
                  child: _callSurface(),
                ),
              ),
              if (trainer) Positioned.fill(child: widget.body!),
              if (handle)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    crossAxisAlignment: trainer
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_chromeOpen && !_hearBlocked) _dock(showChat: false),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          12,
                          0,
                          12,
                          8 + MediaQuery.paddingOf(context).bottom,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.messenger != null) ...[
                              _chatButton(),
                              const SizedBox(width: 8),
                            ],
                            _linkButton(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (_messengerOpen &&
                  _messenger != null &&
                  (!boardFormat || !_boardWidgets))
                Positioned.fill(
                  child: MessengerPanel(
                    room: _messenger!,
                    onClose: _toggleChat,
                  ),
                ),
            ],
          ),
        ),
        if (!handle && (!boardFormat || !_boardWidgets))
          _dock(showChat: widget.messenger != null),
      ],
    );
  }
}

class _ChatButton extends StatelessWidget {
  const _ChatButton({
    required this.label,
    required this.onPressed,
    required this.unread,
  });

  final String label;
  final VoidCallback onPressed;
  final int unread;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: ParentColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: ParentColors.line),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onPressed,
              child: const SizedBox(
                width: 48,
                height: 48,
                child: Icon(Icons.chat_bubble_outline, size: 24),
              ),
            ),
          ),
          if (unread > 0)
            Positioned(
              right: -2,
              top: -2,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: Color(0xFFB42318),
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Text(
                    '${unread > 99 ? 99 : unread}',
                    style: const TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
