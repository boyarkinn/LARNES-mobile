import 'package:larnes_mobile/core/api/trainer_results_api.dart';
import 'package:larnes_mobile/core/time/user_time_zone.dart';
import 'package:larnes_mobile/core/api/trainer_content_bank_api.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:larnes_mobile/core/api/admin_trainers_api.dart';
import 'package:larnes_mobile/core/api/admin_account_api.dart';
import 'package:larnes_mobile/core/api/api_client.dart';
import 'package:larnes_mobile/core/api/auth_api.dart';
import 'package:larnes_mobile/core/auth/external_login.dart';
import 'package:larnes_mobile/core/api/confirm_family_children_api.dart';
import 'package:larnes_mobile/core/api/family_adult_claim_api.dart';
import 'package:larnes_mobile/core/api/family_invites_api.dart';
import 'package:larnes_mobile/core/api/family_join_dedup_api.dart';
import 'package:larnes_mobile/core/api/family_setup_api.dart';
import 'package:larnes_mobile/core/api/guardians_api.dart';
import 'package:larnes_mobile/core/api/lesson_invite_guest_api.dart';
import 'package:larnes_mobile/core/api/network_api.dart';
import 'package:larnes_mobile/core/api/parent_account_api.dart';
import 'package:larnes_mobile/core/api/parent_api.dart';
import 'package:larnes_mobile/core/api/password_reset_api.dart';
import 'package:larnes_mobile/core/api/places_api.dart';
import 'package:larnes_mobile/core/api/time_zone_search_api.dart';
import 'package:larnes_mobile/core/api/register_api.dart';
import 'package:larnes_mobile/core/api/register_school_offers_api.dart';
import 'package:larnes_mobile/core/routing/home_path_mapper.dart';
import 'package:larnes_mobile/features/messenger/messenger_room.dart';
import 'package:larnes_mobile/trainers/runtime/topic_chain_resume_store.dart';

class AuthSession extends ChangeNotifier {
  factory AuthSession({ApiClient? apiClient, ExternalLogin? externalLogin}) {
    final client = apiClient ?? ApiClient();
    return AuthSession._(client, externalLogin);
  }

  AuthSession._(this._client, this.externalLogin) : _authApi = AuthApi(_client);

  final ExternalLogin? externalLogin;
  final ApiClient _client;
  final AuthApi _authApi;

  AuthUser? _user;
  FamilySetupSnapshot? _familySetup;
  bool _isLoading = true;
  String? _topicChainResumePath;

  AuthUser? get user => _user;
  FamilySetupSnapshot? get familySetup => _familySetup;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _user != null;
  String? get topicChainResumePath => _topicChainResumePath;

  /// Для parent: `false` пока gate не пройден (включая незагруженный snapshot).
  bool? get familySetupComplete {
    if (!isParentAccount(_user?.accountType)) {
      return null;
    }
    return _familySetup?.isComplete ?? false;
  }

  AuthApi get authApi => _authApi;

  RegisterApi get registerApi => _client.registerApi;

  PasswordResetApi get passwordResetApi => _client.passwordResetApi;

  TrainerResultsApi get trainerResultsApi => _client.trainerResultsApi;
  ParentApi get parentApi => _client.parentApi;
  TrainerContentBankApi get trainerContentBankApi =>
      _client.trainerContentBankApi;

  ParentAccountApi get parentAccountApi => _client.parentAccountApi;

  AdminAccountApi get adminAccountApi => _client.adminAccountApi;

  AdminTrainersApi get adminTrainersApi => _client.adminTrainersApi;

  FamilySetupApi get familySetupApi => _client.familySetupApi;

  GuardiansApi get guardiansApi => _client.guardiansApi;

  FamilyInvitesApi get familyInvitesApi => _client.familyInvitesApi;

  LessonInviteGuestApi get lessonInviteGuestApi => _client.lessonInviteGuestApi;

  FamilyAdultClaimApi get familyAdultClaimApi => _client.familyAdultClaimApi;

  ConfirmFamilyChildrenApi get confirmFamilyChildrenApi =>
      _client.confirmFamilyChildrenApi;

  FamilyJoinDedupApi get familyJoinDedupApi => _client.familyJoinDedupApi;

  NetworkApi get networkApi => _client.networkApi;

  PlacesApi get placesApi => _client.placesApi;

  TimeZoneSearchApi get timeZoneSearchApi => _client.timeZoneSearchApi;

  RegisterSchoolOffersApi get registerSchoolOffersApi =>
      _client.registerSchoolOffersApi;

  int _parentDataRevision = 0;

  int get parentDataRevision => _parentDataRevision;

  /// Список детей или семьи мог измениться (другая вкладка, join, удаление).
  void notifyParentDataChanged() {
    _parentDataRevision += 1;
    _notifySafely();
  }

  void applyUser(AuthUser user) {
    final oldZone = UserTimeZone.effectiveZone;
    _user = user;
    UserTimeZone.manualZone = user.timeZone;
    UserTimeZone.cityZone = user.cityTimeZone;
    if (oldZone != UserTimeZone.effectiveZone) _parentDataRevision += 1;
    _notifySafely();
  }

  void applyFamilySetup(FamilySetupSnapshot snapshot) {
    _familySetup = snapshot;
    _notifySafely();
  }

  Future<void> refreshFamilySetup({String locale = 'ru'}) async {
    if (!isParentAccount(_user?.accountType)) {
      _familySetup = null;
      _notifySafely();
      return;
    }

    try {
      _familySetup = await _client.familySetupApi.fetchStatus(locale: locale);
      _notifySafely();
    } catch (_) {
      if (_familySetup == null) {
        _familySetup = unsetFamilySetupSnapshot;
        _notifySafely();
      }
    }
  }

  Future<void> saveTimeZone({required bool automatic, String? timeZone}) async {
    final response = await _client.dio.post(
      "/api/account/time-zone",
      data: {
        "mode": automatic ? "auto" : "manual",
        "timeZone": timeZone,
        "deviceTimeZone": UserTimeZone.deviceZone,
      },
    );
    if (response.statusCode != 200) throw StateError("time-zone");
    UserTimeZone.manualZone = automatic ? null : timeZone;
    await refreshUser();
    notifyParentDataChanged();
  }

  Future<void> refreshUser() async {
    try {
      final user = await _authApi.fetchSession();
      _user = user;
      UserTimeZone.manualZone = user?.timeZone;
      UserTimeZone.cityZone = user?.cityTimeZone;
      _notifySafely();
    } catch (_) {
      // keep current user on transient errors
    }
  }

  void _notifySafely() {
    if (!hasListeners) {
      return;
    }

    scheduleMicrotask(() {
      if (hasListeners) {
        notifyListeners();
      }
    });
  }

  Future<String> completeRegistration(UserLoginOutcome result) async {
    _user = result.user;
    UserTimeZone.manualZone = result.user.timeZone;
    UserTimeZone.cityZone = result.user.cityTimeZone;
    await refreshFamilySetup();
    _notifySafely();
    return result.homePath;
  }

  Future<void>? _bootstrapInFlight;

  Future<void> bootstrap() =>
      _bootstrapInFlight ??= _bootstrap().whenComplete(() {
        _bootstrapInFlight = null;
      });

  Future<void> _bootstrap() async {
    _isLoading = true;
    _topicChainResumePath = null;
    _notifySafely();
    try {
      _user = await _authApi.fetchSession();
      UserTimeZone.manualZone = _user?.timeZone;
      UserTimeZone.cityZone = _user?.cityTimeZone;
      if (isParentAccount(_user?.accountType)) {
        try {
          _familySetup = await _client.familySetupApi.fetchStatus();
        } catch (_) {
          _familySetup = unsetFamilySetupSnapshot;
        }
      } else {
        _familySetup = null;
      }
      if (isParentAccount(_user?.accountType) && familySetupComplete == true) {
        try {
          _topicChainResumePath = await TopicChainResumeStore.read(_user!.id);
        } catch (_) {
          /* Cache availability cannot change authentication. */
        }
      }
    } catch (_) {
      _user = null;
      UserTimeZone.manualZone = null;
      UserTimeZone.cityZone = null;
      _familySetup = null;
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  Future<LoginOutcome> login({
    required String login,
    required String password,
    String locale = 'ru',
    bool rememberMe = false,
  }) async {
    final outcome = await _authApi.login(
      login: login,
      password: password,
      locale: locale,
      rememberMe: rememberMe,
    );

    if (outcome is UserLoginOutcome) {
      _user = outcome.user;
      UserTimeZone.manualZone = outcome.user.timeZone;
      UserTimeZone.cityZone = outcome.user.cityTimeZone;
      await refreshFamilySetup(locale: locale);
      _notifySafely();
    }

    return outcome;
  }

  Future<void> saveInterfaceLocale(String code) async {
    if (!isAuthenticated || (code != 'en' && code != 'ru')) return;
    try {
      await _authApi.saveInterfaceLocale(code);
    } catch (_) {}
  }

  Future<void> logout() async {
    await MessengerRooms.clear();
    await _authApi.logout();
    final oldUserId = _user?.id;
    if (oldUserId != null) {
      try {
        await TopicChainResumeStore.clear(oldUserId);
      } catch (_) {
        /* optional resume pointer */
      }
    }
    _topicChainResumePath = null;
    _user = null;
    UserTimeZone.manualZone = null;
    UserTimeZone.cityZone = null;
    _familySetup = null;
    _notifySafely();
  }

  Future<void> persistToken(String token) async {
    await _client.tokenStorage.writeToken(token);
  }
}
