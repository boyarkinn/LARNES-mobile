/// Maps web home paths from the API to mobile routes.
String mapHomePathToMobile(String webPath) {
  final path = webPath.split('?').first;
  if (path == '/parent/family-setup') {
    return '/parent/family-setup';
  }
  if (path == '/parent/family-join-dedup' ||
      path.startsWith('/parent/family-join-dedup')) {
    return '/parent/family-join-dedup';
  }
  if (path == '/parent' || path.startsWith('/parent/')) {
    return '/parent';
  }
  if (path == '/network' || path.startsWith('/network/')) {
    return '/network';
  }
  if (path == '/admin' || path.startsWith('/admin/')) {
    return '/admin';
  }
  return '/home';
}

/// Fallback when API did not return homePath (splash after session restore).
String defaultMobileHomeForAccountType(String? accountType) {
  switch (accountType) {
    case 'parent':
      return '/parent';
    case 'network_owner':
    case 'staff':
      return '/network';
    case 'admin':
      return '/admin';
    default:
      return '/home';
  }
}

bool isAdminAccount(String? accountType) => accountType == 'admin';

bool isAdminRoute(String path) =>
    path == '/admin' || path.startsWith('/admin/');

bool isParentAccount(String? accountType) => accountType == 'parent';

bool isNetworkPanelAccount(String? accountType) =>
    accountType == 'network_owner' || accountType == 'staff';

bool isNetworkRoute(String path) =>
    path == '/network' || path.startsWith('/network/');

bool isKioskEnrollRoute(String path) => path == '/kiosk/enroll';

bool isKioskRoute(String path) =>
    path == '/kiosk' || path.startsWith('/kiosk/');

const kioskLoginRedirect = '/login?from=%2Fkiosk';

/// Normal login after kiosk device session was cleared (unbind / revoked).
const defaultLoginRoute = '/login';

bool isFamilySetupRoute(String path) =>
    path == '/parent/family-setup' || path.startsWith('/parent/family-setup');

bool isFamilyJoinDedupRoute(String path) {
  final base = path.split('?').first;
  return base == '/parent/family-join-dedup' ||
      base.startsWith('/parent/family-join-dedup');
}

bool isFamilyInviteRoute(String path) {
  final base = path.split('?').first;
  return base == '/invite/family-join-request' ||
      base == '/invite/family-guardian' ||
      base == '/invite/family-adult-claim' ||
      base == '/invite/preaccount-claim' ||
      base.startsWith('/invite/family-join-request') ||
      base.startsWith('/invite/family-guardian') ||
      base.startsWith('/invite/family-adult-claim') ||
      base.startsWith('/invite/preaccount-claim');
}

bool isLessonInviteRoute(String path) {
  final base = path.split('?').first;
  return base == '/invite/lesson' || base.startsWith('/invite/lesson/');
}

bool isOpenInviteRoute(String path) =>
    isFamilyInviteRoute(path) || isLessonInviteRoute(path);

bool isLiveLessonRoomRoute(String path) {
  final parts = path
      .split('?')
      .first
      .split('/')
      .where((part) => part.isNotEmpty)
      .toList();
  return parts.length == 3 && parts[0] == 'parent' && parts[2] == 'lesson';
}

bool isConfirmFamilyChildrenRoute(String path) {
  final base = path.split('?').first;
  return base == '/parent/family/confirm-children' ||
      base.startsWith('/parent/family/confirm-children');
}

bool isAuthRoute(String path) =>
    path == '/login' ||
    path == '/splash' ||
    path.startsWith('/register') ||
    path == '/password-reset' ||
    path.startsWith('/password-reset/');

bool isParentRoute(String path) =>
    path == '/parent' || path.startsWith('/parent/');

bool isParentAccountRoute(String path) {
  final base = path.split('?').first;
  return base == '/parent/account' || base.startsWith('/parent/account/');
}

/// Дети, профили, ДЗ — gate до ответа «семья уже в LARNES?».
bool isParentChildrenRoute(String path) {
  if (!isParentRoute(path)) {
    return false;
  }
  if (isParentAccountRoute(path) ||
      isFamilySetupRoute(path) ||
      isFamilyJoinDedupRoute(path) ||
      isConfirmFamilyChildrenRoute(path) ||
      isLiveLessonRoomRoute(path)) {
    return false;
  }
  return true;
}

bool parentNeedsFamilySetup(String? accountType, bool? familySetupComplete) =>
    isParentAccount(accountType) && familySetupComplete != true;

/// Redirect target for [GoRouter], or `null` when navigation may proceed.
String? resolveAppRedirect({
  String? from,
  String? requestedLocation,
  required bool isLoading,
  required bool isAuthenticated,
  required String path,
  required String? accountType,
  bool hasDeviceToken = false,
  bool? familySetupComplete,
  String? parentTrainerResumePath,
}) {
  // Public poll links work without login or the family setup gate.
  if (path.split('?').first == '/availability') return null;
  if (isKioskEnrollRoute(path)) {
    if (hasDeviceToken) {
      return '/kiosk';
    }
    return '/kiosk';
  }

  if (isKioskRoute(path)) {
    if (!hasDeviceToken) {
      if (path == '/kiosk') {
        return null;
      }
      return '/kiosk';
    }
    return null;
  }

  if (!isLoading &&
      !isAuthenticated &&
      !isAuthRoute(path) &&
      !isOpenInviteRoute(path)) {
    return authPath('/login', requestedLocation);
  }

  if (isAuthenticated && isParentRoute(path) && !isParentAccount(accountType)) {
    return defaultMobileHomeForAccountType(accountType);
  }

  if (isAuthenticated && isAdminRoute(path) && !isAdminAccount(accountType)) {
    return defaultMobileHomeForAccountType(accountType);
  }

  if (isAuthenticated &&
      isNetworkRoute(path) &&
      !isNetworkPanelAccount(accountType)) {
    return defaultMobileHomeForAccountType(accountType);
  }

  if (isAuthenticated && isAdminAccount(accountType) && path == '/home') {
    return '/admin';
  }

  if (isAuthenticated && isParentAccount(accountType)) {
    if (parentNeedsFamilySetup(accountType, familySetupComplete)) {
      if (isParentChildrenRoute(path)) {
        return authPath('/parent/family-setup', requestedLocation);
      }
    } else if (isFamilySetupRoute(path)) {
      return allowedDestination('parent', from) ?? '/parent';
    }
  }

  if (isAuthenticated && (path == '/login' || path == '/splash')) {
    if (path == '/login' && from != null) {
      return resolvePostAuthDestination(
        accountType: accountType,
        homePath: defaultMobileHomeForAccountType(accountType),
        familySetupComplete: familySetupComplete,
        redirectPath: from,
      );
    }
    if (path == '/splash') {
      if (hasDeviceToken) return '/kiosk';
      if (isParentAccount(accountType) &&
          familySetupComplete == true &&
          isParentTopicChainResumePath(parentTrainerResumePath)) {
        return parentTrainerResumePath;
      }
    }
    return resolveAuthenticatedHome(
      accountType: accountType,
      familySetupComplete: familySetupComplete,
    );
  }

  return null;
}

String resolveAuthenticatedHome({
  required String? accountType,
  bool? familySetupComplete,
}) {
  if (isParentAccount(accountType) && familySetupComplete != true) {
    return '/parent/family-setup';
  }
  return defaultMobileHomeForAccountType(accountType);
}

/// Явный переход на gate из children-зоны.
String resolveParentChildrenDestination({required bool? familySetupComplete}) {
  if (familySetupComplete != true) {
    return '/parent/family-setup';
  }
  return '/parent';
}

const _invitePaths = {
  '/invite/lesson',
  '/invite/family-guardian',
  '/invite/family-join-request',
  '/invite/family-adult-claim',
  '/invite/preaccount-claim',
};

String? _safePath(String? raw) {
  if (raw == null ||
      !raw.startsWith('/') ||
      raw.startsWith('//') ||
      RegExp(r'[\x00-\x1f\\#]').hasMatch(raw)) {
    return null;
  }
  final path = raw.split('?').first;
  if (RegExp(r'%(2e|2f|5c)', caseSensitive: false).hasMatch(path) ||
      path.split('/').any((part) => part == '..' || part == '.') ||
      Uri.tryParse(raw) == null ||
      isFamilySetupRoute(path)) {
    return null;
  }
  if (_invitePaths.contains(path) ||
      isParentRoute(path) ||
      isNetworkRoute(path) ||
      isAdminRoute(path) ||
      path == '/home') {
    return path;
  }
  return null;
}

String authPath(String route, String? from) => _safePath(from) == null
    ? route
    : '$route?from=${Uri.encodeComponent(from!)}';

String registrationPath(String? from) {
  final path = _safePath(from);
  if (const {'/invite/family-guardian', '/invite/family-join-request', '/invite/lesson'}.contains(path)
      && (Uri.tryParse(from!)?.queryParameters['token']?.trim().isNotEmpty ?? false)) {
    return authPath('/register/parent/contact', from);
  }
  return authPath('/register', from);
}

String? allowedDestination(String? accountType, String? from) {
  final path = _safePath(from);
  if (path == null) return null;
  final home = defaultMobileHomeForAccountType(accountType);
  return _invitePaths.contains(path) ||
          path == home ||
          path.startsWith('$home/')
      ? from
      : null;
}

String resolvePostAuthDestination({
  required String? accountType,
  required String homePath,
  bool? familySetupComplete,
  String? redirectPath,
}) {
  final target = allowedDestination(accountType, redirectPath);
  if (parentNeedsFamilySetup(accountType, familySetupComplete)) {
    if (target != null &&
        const {
          '/invite/family-guardian',
          '/invite/family-adult-claim',
          '/invite/preaccount-claim',
        }.contains(target.split('?').first)) {
      return target;
    }
    return authPath('/parent/family-setup', target);
  }
  return target ?? mapHomePathToMobile(homePath);
}

/// Post-bootstrap navigation from `/splash`.
String resolveSplashDestination({
  required bool hasDeviceToken,
  required bool isAuthenticated,
  required String? accountType,
  bool? familySetupComplete,
  String? parentTrainerResumePath,
}) {
  if (hasDeviceToken) {
    return '/kiosk';
  }
  if (isAuthenticated) {
    if (isParentAccount(accountType) &&
        familySetupComplete == true &&
        isParentTopicChainResumePath(parentTrainerResumePath)) {
      return parentTrainerResumePath!;
    }
    return resolveAuthenticatedHome(
      accountType: accountType,
      familySetupComplete: familySetupComplete,
    );
  }
  return '/login';
}

bool isParentTopicChainResumePath(String? path) {
  const id =
      r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}';
  return path != null &&
      (RegExp(
            '^/parent/$id/trainers/play/topic-chain-flash\$',
          ).hasMatch(path) ||
          RegExp('^/parent/$id/homework/$id\$').hasMatch(path));
}
