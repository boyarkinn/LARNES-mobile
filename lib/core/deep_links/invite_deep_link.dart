import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'availability_link.dart';

/// Maps a trusted /{locale}/invite/... → in-app /invite/... path.
String? mapInviteUriToAppPath(Uri uri) {
  if (!isLarnesWebLink(uri)) return null;
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.isEmpty) {
    return null;
  }

  final inviteIndex = segments.indexOf('invite');
  if (inviteIndex < 0 ||
      inviteIndex > 1 ||
      (inviteIndex == 1 &&
          !const ['ru', 'en', 'ar'].contains(segments.first))) {
    return null;
  }

  final inviteParts = segments.sublist(inviteIndex);
  if (inviteParts.length != 2) {
    return null;
  }

  var kind = inviteParts[1];
  if (kind == 'preaccount-claim') {
    kind = 'family-adult-claim';
  }

  final allowed = {
    'family-adult-claim',
    'family-guardian',
    'family-join-request',
    'lesson',
  };
  if (!allowed.contains(kind)) {
    return null;
  }

  final token = uri.queryParameters['token']?.trim() ?? '';
  if (token.isEmpty) {
    return '/invite/$kind';
  }
  return '/invite/$kind?token=${Uri.encodeComponent(token)}';
}

/// Listens for App Links / Universal Links and navigates via [router].
class InviteDeepLinkBinder extends StatefulWidget {
  const InviteDeepLinkBinder({
    super.key,
    required this.router,
    required this.child,
  });

  final GoRouter router;
  final Widget child;

  @override
  State<InviteDeepLinkBinder> createState() => _InviteDeepLinkBinderState();
}

class _InviteDeepLinkBinderState extends State<InviteDeepLinkBinder> {
  final _appLinks = AppLinks();
  var _bound = false;
  StreamSubscription<Uri>? _links;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  Future<void> _bind() async {
    if (_bound) {
      return;
    }
    _bound = true;

    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) {
        _go(initial);
      }
    } catch (_) {
      // ignore cold-start parse errors
    }

    if (!mounted) return;
    _links = _appLinks.uriLinkStream.listen((uri) {
      _go(uri);
    }, onError: (_) {});
  }

  void _go(Uri uri) {
    if (!mounted || !isLarnesWebLink(uri)) return;
    final path = mapAvailabilityUriToAppPath(uri) ?? mapInviteUriToAppPath(uri);
    if (path == null || path.isEmpty) {
      return;
    }
    widget.router.go(path);
  }

  @override
  void dispose() {
    _links?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
