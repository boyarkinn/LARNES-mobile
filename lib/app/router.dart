import 'package:larnes_mobile/features/auth/registration_locale.dart';
import 'package:larnes_mobile/features/admin/screens/account/account_city_screen.dart';
import 'package:flutter/material.dart';
import 'package:larnes_mobile/features/availability/availability_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:larnes_mobile/core/auth/auth_session.dart';
import 'package:larnes_mobile/core/kiosk/kiosk_route_state.dart';
import 'package:larnes_mobile/core/routing/home_path_mapper.dart';
import 'package:larnes_mobile/features/admin/screens/account/account_change_contact_screen.dart';
import 'package:larnes_mobile/features/admin/screens/account/account_hub_screen.dart';
import 'package:larnes_mobile/features/admin/screens/account/account_login_screen.dart';
import 'package:larnes_mobile/features/admin/screens/account/account_password_screen.dart';
import 'package:larnes_mobile/features/admin/screens/account/account_profile_screen.dart';
import 'package:larnes_mobile/features/admin/screens/trainer_detail_screen.dart';
import 'package:larnes_mobile/features/admin/screens/admin_trainer_play_screen.dart';
import 'package:larnes_mobile/features/admin/models/trainer_play.dart';
import 'package:larnes_mobile/features/admin/screens/trainers_catalog_screen.dart';
import 'package:larnes_mobile/features/admin/widgets/admin_shell_scaffold.dart';
import 'package:larnes_mobile/features/auth/models/register_flow.dart';
import 'package:larnes_mobile/features/auth/models/password_reset_flow.dart';
import 'package:larnes_mobile/features/auth/screens/login_screen.dart';
import 'package:larnes_mobile/features/auth/screens/password_reset_contact_screen.dart';
import 'package:larnes_mobile/features/auth/screens/password_reset_otp_screen.dart';
import 'package:larnes_mobile/features/auth/screens/password_reset_password_screen.dart';
import 'package:larnes_mobile/features/auth/screens/register_contact_screen.dart';
import 'package:larnes_mobile/features/auth/screens/register_otp_screen.dart';
import 'package:larnes_mobile/features/auth/screens/register_profile_screen.dart';
import 'package:larnes_mobile/features/auth/screens/register_school_offers_screen.dart';
import 'package:larnes_mobile/features/auth/screens/register_type_screen.dart';
import 'package:larnes_mobile/features/auth/screens/splash_screen.dart';
import 'package:larnes_mobile/features/kiosk/screens/kiosk_settings_screen.dart';
import 'package:larnes_mobile/features/kiosk/screens/kiosk_shell.dart';
import 'package:larnes_mobile/features/network/screens/network_centers_screen.dart';
import 'package:larnes_mobile/features/parent/models/parent_program.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_change_contact_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_data_request_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_safety_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_child_detail_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_children_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_relationship_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_city_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_date_of_birth_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_edit_child_screen.dart';
import 'package:larnes_mobile/features/invite/screens/family_adult_claim_invite_screen.dart';
import 'package:larnes_mobile/features/invite/screens/family_guardian_invite_screen.dart';
import 'package:larnes_mobile/features/invite/screens/family_join_request_invite_screen.dart';
import 'package:larnes_mobile/features/invite/screens/lesson_invite_exit_screen.dart';
import 'package:larnes_mobile/features/invite/screens/lesson_invite_guest_room_screen.dart';
import 'package:larnes_mobile/features/invite/screens/lesson_invite_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_hub_screen.dart';
import 'package:larnes_mobile/features/parent/screens/confirm_family_children_screen.dart';
import 'package:larnes_mobile/features/parent/screens/family_join_dedup_screen.dart';
import 'package:larnes_mobile/features/parent/screens/family_setup_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_login_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_password_screen.dart';
import 'package:larnes_mobile/features/parent/screens/account/account_profile_screen.dart';
import 'package:larnes_mobile/features/parent/screens/add_child_screen.dart';
import 'package:larnes_mobile/features/parent/screens/child_picker_screen.dart';
import 'package:larnes_mobile/features/messenger/child_chats_screen.dart';
import 'package:larnes_mobile/features/parent/screens/child_profile_screen.dart';
import 'package:larnes_mobile/features/parent/screens/direction_programs_screen.dart';
import 'package:larnes_mobile/features/parent/screens/homework_list_screen.dart';
import 'package:larnes_mobile/features/parent/screens/homework_player_screen.dart';
import 'package:larnes_mobile/features/parent/screens/live_lesson_room_screen.dart';
import 'package:larnes_mobile/features/parent/screens/program_player_screen.dart';
import 'package:larnes_mobile/features/parent/screens/study_hub_screen.dart';
import 'package:larnes_mobile/features/parent/screens/courses_directions_screen.dart';
import 'package:larnes_mobile/features/parent/screens/trainers/trainer_params_screen.dart';
import 'package:larnes_mobile/features/parent/screens/trainers/trainer_play_screen.dart';
import 'package:larnes_mobile/features/parent/screens/trainers/trainers_directions_screen.dart';
import 'package:larnes_mobile/features/parent/screens/trainers/trainers_list_screen.dart';
import 'package:larnes_mobile/features/parent/screens/reward_shop_detail_screen.dart';
import 'package:larnes_mobile/features/parent/screens/rewards_shops_screen.dart';
import 'package:larnes_mobile/features/parent/models/parent_activity.dart';
import 'package:larnes_mobile/features/parent/screens/activity/parent_attendance_classes_screen.dart';
import 'package:larnes_mobile/features/parent/screens/activity/parent_attendance_calendar_screen.dart';
import 'package:larnes_mobile/features/parent/screens/activity/parent_schedule_day_screen.dart';
import 'package:larnes_mobile/features/parent/screens/activity/parent_payments_screen.dart';
import 'package:larnes_mobile/features/parent/screens/activity/parent_payment_receipt_screen.dart';
import 'package:larnes_mobile/features/parent/screens/activity/parent_payment_accrual_screen.dart';
import 'package:larnes_mobile/features/parent/widgets/parent_shell_scaffold.dart';
import 'package:larnes_mobile/features/shell/home_placeholder_screen.dart';

final _parentChildrenNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'parentChildren',
);
final _parentAccountNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'parentAccount',
);
final _adminAccountNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'adminAccount',
);
final _adminTrainersNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'adminTrainers',
);

GoRouter createAppRouter({
  required AuthSession authSession,
  required KioskRouteState kioskRouteState,
}) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: Listenable.merge([authSession, kioskRouteState]),
    redirect: (context, state) {
      return resolveAppRedirect(
        isLoading: authSession.isLoading,
        isAuthenticated: authSession.isAuthenticated,
        path: state.matchedLocation,
        requestedLocation: state.uri.toString(),
        from: state.uri.queryParameters['from'],
        accountType: authSession.user?.accountType,
        hasDeviceToken: kioskRouteState.hasDeviceToken,
        familySetupComplete: authSession.familySetupComplete,
        parentTrainerResumePath: authSession.topicChainResumePath,
      );
    },
    routes: [
      GoRoute(
        path: '/availability',
        builder: (context, state) => AvailabilityScreen(
          key: ValueKey(state.uri.toString()),
          route: state.uri,
        ),
      ),
      GoRoute(
        path: '/splash',
        builder: (context, state) => SplashScreen(
          authSession: authSession,
          kioskRouteState: kioskRouteState,
        ),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => RegistrationLocale(child: LoginScreen(
          authSession: authSession,
          redirectPath: state.uri.queryParameters['from'],
        )),
      ),
      GoRoute(
        path: '/password-reset',
        builder: (context, state) => RegistrationLocale(child: const PasswordResetContactScreen()),
        routes: [
          GoRoute(
            path: 'otp',
            builder: (context, state) {
              final flow = state.extra;
              if (flow is! PasswordResetFlowData) {
                return RegistrationLocale(child: const PasswordResetContactScreen());
              }
              return RegistrationLocale(child: PasswordResetOtpScreen(flow: flow));
            },
          ),
          GoRoute(
            path: 'password',
            builder: (context, state) {
              final flow = state.extra;
              if (flow is! PasswordResetFlowData) {
                return RegistrationLocale(child: const PasswordResetContactScreen());
              }
              return RegistrationLocale(child: PasswordResetPasswordScreen(flow: flow));
            },
          ),
        ],
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) =>
            RegistrationLocale(child: const RegisterTypeScreen()),
        routes: [
          GoRoute(
            path: ':type/contact',
            builder: (context, state) {
              final type = RegisterAccountType.fromSlug(
                state.pathParameters['type'],
              );
              if (type == null) {
                return RegistrationLocale(child: const RegisterTypeScreen());
              }
              return RegistrationLocale(
                child: RegisterContactScreen(accountType: type, redirectPath: state.uri.queryParameters['from']),
              );
            },
          ),
          GoRoute(
            path: ':type/otp',
            builder: (context, state) {
              final flow = state.extra;
              if (flow is! RegisterFlowData) {
                return RegistrationLocale(child: const RegisterTypeScreen());
              }
              return RegistrationLocale(child: RegisterOtpScreen(flow: flow));
            },
          ),
          GoRoute(
            path: 'parent/school-offers',
            builder: (context, state) {
              final flow = state.extra;
              if (flow is! RegisterFlowData) {
                return RegistrationLocale(child: const RegisterTypeScreen());
              }
              return RegistrationLocale(
                child: RegisterSchoolOffersScreen(flow: flow),
              );
            },
          ),
          GoRoute(
            path: ':type/profile',
            builder: (context, state) {
              final flow = state.extra;
              if (flow is! RegisterFlowData) {
                return RegistrationLocale(child: const RegisterTypeScreen());
              }
              return RegistrationLocale(
                child: RegisterProfileScreen(flow: flow),
              );
            },
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return ParentShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          // Account branch first: go_router matches branches in order, so
          // `/parent/account` must win over children `:childId`.
          StatefulShellBranch(
            navigatorKey: _parentAccountNavigatorKey,
            routes: [
              GoRoute(
                path: '/parent/account',
                builder: (context, state) => const AccountHubScreen(),
                routes: [
                  GoRoute(
                    path: 'profile',
                    builder: (context, state) => const AccountProfileScreen(),
                  ),
                  GoRoute(
                    path: 'date-of-birth',
                    builder: (context, state) =>
                        const AccountDateOfBirthScreen(),
                  ),
                  GoRoute(
                    path: 'relationship',
                    builder: (context, state) {
                      final relationship =
                          state.uri.queryParameters['relationship'];
                      return AccountRelationshipScreen(
                        initialRelationship: relationship,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'city',
                    builder: (context, state) => const AccountCityScreen(),
                  ),
                  GoRoute(
                    path: 'login',
                    builder: (context, state) => const AccountLoginScreen(),
                  ),
                  GoRoute(
                    path: 'phone',
                    builder: (context, state) =>
                        const AccountChangeContactScreen(
                          channel: AccountContactChangeChannel.phone,
                        ),
                  ),
                  GoRoute(
                    path: 'email',
                    builder: (context, state) =>
                        const AccountChangeContactScreen(
                          channel: AccountContactChangeChannel.email,
                        ),
                  ),
                  GoRoute(
                    path: 'password',
                    builder: (context, state) => const AccountPasswordScreen(),
                  ),
                  GoRoute(
                    path: 'guardians',
                    redirect: (context, state) => '/parent/account',
                  ),
                  GoRoute(
                    path: 'data-request',
                    builder: (context, state) =>
                        const AccountDataRequestScreen(),
                  ),
                  GoRoute(
                    path: 'safety',
                    builder: (context, state) => const AccountSafetyScreen(),
                  ),
                  GoRoute(
                    path: 'children',
                    builder: (context, state) => const AccountChildrenScreen(),
                    routes: [
                      GoRoute(
                        path: ':childId',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          if (childId == null || childId.isEmpty) {
                            return const AccountChildrenScreen();
                          }
                          return AccountChildDetailScreen(childId: childId);
                        },
                        routes: [
                          GoRoute(
                            path: 'edit',
                            builder: (context, state) {
                              final childId = state.pathParameters['childId'];
                              if (childId == null || childId.isEmpty) {
                                return const AccountChildrenScreen();
                              }
                              return AccountEditChildScreen(childId: childId);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _parentChildrenNavigatorKey,
            routes: [
              GoRoute(
                path: '/parent',
                builder: (context, state) => const ChildPickerScreen(),
                routes: [
                  GoRoute(
                    path: 'children/new',
                    builder: (context, state) => const AddChildScreen(),
                  ),
                  GoRoute(
                    path: 'family-setup',
                    builder: (context, state) => FamilySetupScreen(redirectPath: state.uri.queryParameters['from']),
                  ),
                  GoRoute(
                    path: 'family/confirm-children',
                    builder: (context, state) =>
                        const ConfirmFamilyChildrenScreen(),
                  ),
                  GoRoute(
                    path: 'family-join-dedup',
                    builder: (context, state) {
                      final token = state.uri.queryParameters['token'] ?? '';
                      final kind = state.uri.queryParameters['kind'] ?? '';
                      return FamilyJoinDedupScreen(token: token, kind: kind);
                    },
                  ),
                  GoRoute(
                    path: ':childId',
                    redirect: (context, state) {
                      final childId = state.pathParameters['childId'];
                      if (childId == 'family-setup') {
                        return '/parent/family-setup';
                      }
                      if (childId == 'family' ||
                          childId == 'confirm-children') {
                        return '/parent/family/confirm-children';
                      }
                      if (childId == 'family-join-dedup') {
                        final query = state.uri.query;
                        return query.isEmpty
                            ? '/parent/family-join-dedup'
                            : '/parent/family-join-dedup?$query';
                      }
                      return null;
                    },
                    builder: (context, state) {
                      final childId = state.pathParameters['childId'];
                      if (childId == null || childId.isEmpty) {
                        return const ChildPickerScreen();
                      }
                      return StudyHubScreen(childId: childId);
                    },
                    routes: [
                      GoRoute(
                        path: 'profile',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          if (childId == null || childId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return ChildProfileScreen(
                            childId: childId,
                            origin: childProfileOriginFromQuery(
                              state.uri.queryParameters['from'],
                            ),
                          );
                        },
                      ),
                      GoRoute(
                        path: 'chats',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          if (childId == null || childId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return ChildChatsScreen(
                            childId: childId,
                            initialLessonId: state.uri.queryParameters['chat'],
                          );
                        },
                      ),
                      GoRoute(
                        path: 'lesson',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          if (childId == null || childId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          final sessionId =
                              state.uri.queryParameters['sessionId'];
                          return LiveLessonRoomScreen(
                            key: ValueKey((childId, sessionId)),
                            childId: childId,
                            sessionId: sessionId,
                          );
                        },
                      ),
                      GoRoute(
                        path: 'homework',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          if (childId == null || childId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return HomeworkListScreen(childId: childId);
                        },
                        routes: [
                          GoRoute(
                            path: ':assignmentId',
                            builder: (context, state) {
                              final childId = state.pathParameters['childId'];
                              final assignmentId =
                                  state.pathParameters['assignmentId'];
                              if (childId == null ||
                                  childId.isEmpty ||
                                  assignmentId == null ||
                                  assignmentId.isEmpty) {
                                return const ChildPickerScreen();
                              }
                              return HomeworkPlayerScreen(
                                childId: childId,
                                assignmentId: assignmentId,
                              );
                            },
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'trainers',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          if (childId == null || childId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return TrainersDirectionsScreen(childId: childId);
                        },
                        routes: [
                          GoRoute(
                            path: 'play/:trainerKey',
                            builder: (context, state) {
                              final childId = state.pathParameters['childId'];
                              final trainerKey =
                                  state.pathParameters['trainerKey'];
                              if (childId == null ||
                                  childId.isEmpty ||
                                  trainerKey == null ||
                                  trainerKey.isEmpty) {
                                return const ChildPickerScreen();
                              }
                              return TrainerPlayScreen(
                                childId: childId,
                                trainerKey: trainerKey,
                              );
                            },
                          ),
                          GoRoute(
                            path: ':direction',
                            builder: (context, state) {
                              final childId = state.pathParameters['childId'];
                              final direction =
                                  state.pathParameters['direction'];
                              if (childId == null ||
                                  childId.isEmpty ||
                                  direction == null ||
                                  direction.isEmpty) {
                                return const ChildPickerScreen();
                              }
                              return TrainersListScreen(
                                childId: childId,
                                direction: direction,
                              );
                            },
                            routes: [
                              GoRoute(
                                path: ':trainerKey',
                                builder: (context, state) {
                                  final childId =
                                      state.pathParameters['childId'];
                                  final direction =
                                      state.pathParameters['direction'];
                                  final trainerKey =
                                      state.pathParameters['trainerKey'];
                                  if (childId == null ||
                                      childId.isEmpty ||
                                      direction == null ||
                                      direction.isEmpty ||
                                      trainerKey == null ||
                                      trainerKey.isEmpty) {
                                    return const ChildPickerScreen();
                                  }
                                  return TrainerParamsScreen(
                                    childId: childId,
                                    direction: direction,
                                    trainerKey: trainerKey,
                                  );
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'courses',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          if (childId == null || childId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return CoursesDirectionsScreen(childId: childId);
                        },
                      ),
                      GoRoute(
                        path: 'rewards',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          if (childId == null || childId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return RewardsShopsScreen(childId: childId);
                        },
                        routes: [
                          GoRoute(
                            path: ':shopId',
                            builder: (context, state) {
                              final childId = state.pathParameters['childId'];
                              final shopId = state.pathParameters['shopId'];
                              if (childId == null ||
                                  childId.isEmpty ||
                                  shopId == null ||
                                  shopId.isEmpty) {
                                return const ChildPickerScreen();
                              }
                              return RewardShopDetailScreen(
                                childId: childId,
                                shopId: shopId,
                              );
                            },
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'activity/attendance',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          if (childId == null || childId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return ParentAttendanceClassesScreen(
                            childId: childId,
                          );
                        },
                        routes: [
                          GoRoute(
                            path: ':groupId',
                            builder: (context, state) {
                              final childId = state.pathParameters['childId'];
                              final groupId = state.pathParameters['groupId'];
                              if (childId == null ||
                                  childId.isEmpty ||
                                  groupId == null ||
                                  groupId.isEmpty) {
                                return const ChildPickerScreen();
                              }
                              final extra = state.extra;
                              final placeId =
                                  extra is String && extra.isNotEmpty
                                  ? extra
                                  : parentActivitySummaryPlaceId;
                              return ParentAttendanceCalendarScreen(
                                childId: childId,
                                groupId: groupId,
                                placeId: placeId,
                              );
                            },
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'activity/schedule',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          if (childId == null || childId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return ParentScheduleDayScreen(childId: childId);
                        },
                      ),
                      GoRoute(
                        path: 'activity/payments',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          if (childId == null || childId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return ParentPaymentsScreen(childId: childId);
                        },
                      ),
                      GoRoute(
                        path: 'activity/payments/receipts/:batchId',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          final batchId = state.pathParameters['batchId'];
                          if (childId == null ||
                              childId.isEmpty ||
                              batchId == null ||
                              batchId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return ParentPaymentReceiptScreen(
                            childId: childId,
                            batchId: batchId,
                          );
                        },
                      ),
                      GoRoute(
                        path: 'activity/payments/accruals/:batchId',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          final batchId = state.pathParameters['batchId'];
                          if (childId == null ||
                              childId.isEmpty ||
                              batchId == null ||
                              batchId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return ParentPaymentAccrualScreen(
                            childId: childId,
                            batchId: batchId,
                          );
                        },
                      ),
                      GoRoute(
                        path: 'directions/:directionId',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          final directionId =
                              state.pathParameters['directionId'];
                          if (childId == null ||
                              childId.isEmpty ||
                              directionId == null ||
                              directionId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          final extra = state.extra;
                          DirectionProgramsRouteExtra? routeExtra;
                          if (extra is DirectionProgramsRouteExtra) {
                            routeExtra = extra;
                          } else if (extra is String) {
                            routeExtra = DirectionProgramsRouteExtra(
                              directionTitle: extra,
                              directionSlug: '',
                            );
                          }
                          return DirectionProgramsScreen(
                            childId: childId,
                            directionId: directionId,
                            directionTitle: routeExtra?.directionTitle ?? '',
                            directionSlug: routeExtra?.directionSlug ?? '',
                            sortOrder: routeExtra?.sortOrder ?? 0,
                          );
                        },
                      ),
                      GoRoute(
                        path: 'programs/:programId',
                        builder: (context, state) {
                          final childId = state.pathParameters['childId'];
                          final programId = state.pathParameters['programId'];
                          if (childId == null ||
                              childId.isEmpty ||
                              programId == null ||
                              programId.isEmpty) {
                            return const ChildPickerScreen();
                          }
                          return ProgramPlayerScreen(
                            childId: childId,
                            programId: programId,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AdminShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            navigatorKey: _adminAccountNavigatorKey,
            routes: [
              GoRoute(
                path: '/admin/account',
                builder: (context, state) => const AdminAccountHubScreen(),
                routes: [
                  GoRoute(
                    path: 'city',
                    builder: (context, state) => const AdminAccountCityScreen(),
                  ),
                  GoRoute(
                    path: 'profile',
                    builder: (context, state) =>
                        const AdminAccountProfileScreen(),
                  ),
                  GoRoute(
                    path: 'login',
                    builder: (context, state) =>
                        const AdminAccountLoginScreen(),
                  ),
                  GoRoute(
                    path: 'phone',
                    builder: (context, state) =>
                        const AdminAccountChangeContactScreen(
                          channel: AdminAccountContactChangeChannel.phone,
                        ),
                  ),
                  GoRoute(
                    path: 'email',
                    builder: (context, state) =>
                        const AdminAccountChangeContactScreen(
                          channel: AdminAccountContactChangeChannel.email,
                        ),
                  ),
                  GoRoute(
                    path: 'password',
                    builder: (context, state) =>
                        const AdminAccountPasswordScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _adminTrainersNavigatorKey,
            routes: [
              GoRoute(
                path: '/admin',
                builder: (context, state) => const TrainersCatalogScreen(),
                routes: [
                  GoRoute(
                    path: 'trainers/:trainerKey',
                    builder: (context, state) {
                      final trainerKey = state.pathParameters['trainerKey'];
                      if (trainerKey == null || trainerKey.isEmpty) {
                        return const TrainersCatalogScreen();
                      }
                      return TrainerDetailScreen(trainerKey: trainerKey);
                    },
                    routes: [
                      GoRoute(
                        path: 'play',
                        builder: (context, state) {
                          final trainerKey = state.pathParameters['trainerKey'];
                          final launch = state.extra;
                          if (trainerKey == null ||
                              trainerKey.isEmpty ||
                              launch is! AdminTrainerPlayLaunch ||
                              launch.trainerKey != trainerKey) {
                            return TrainerDetailScreen(
                              trainerKey: trainerKey ?? '',
                            );
                          }
                          return AdminTrainerPlayScreen(launch: launch);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/invite/lesson/left',
        builder: (context, state) {
          final token = state.uri.queryParameters['token'] ?? '';
          return LessonInviteExitScreen(key: ValueKey(token), token: token);
        },
      ),
      GoRoute(
        path: '/invite/lesson/room',
        builder: (context, state) {
          final token = state.uri.queryParameters['token'] ?? '';
          return LessonInviteGuestRoomScreen(
            key: ValueKey(token),
            token: token,
          );
        },
      ),
      GoRoute(
        path: '/invite/lesson',
        builder: (context, state) {
          final token = state.uri.queryParameters['token'] ?? '';
          return LessonInviteScreen(token: token);
        },
      ),
      GoRoute(
        path: '/invite/family-join-request',
        builder: (context, state) {
          final token = state.uri.queryParameters['token'] ?? '';
          return FamilyJoinRequestInviteScreen(token: token);
        },
      ),
      GoRoute(
        path: '/invite/family-guardian',
        builder: (context, state) {
          final token = state.uri.queryParameters['token'] ?? '';
          return FamilyGuardianInviteScreen(token: token);
        },
      ),
      GoRoute(
        path: '/invite/family-adult-claim',
        builder: (context, state) {
          final token = state.uri.queryParameters['token'] ?? '';
          return FamilyAdultClaimInviteScreen(token: token);
        },
      ),
      GoRoute(
        path: '/invite/preaccount-claim',
        redirect: (context, state) {
          final token = state.uri.queryParameters['token'] ?? '';
          final query = token.isEmpty
              ? ''
              : '?token=${Uri.encodeComponent(token)}';
          return '/invite/family-adult-claim$query';
        },
      ),
      GoRoute(
        path: '/network',
        builder: (context, state) => const NetworkCentersScreen(),
      ),
      GoRoute(
        path: '/kiosk/enroll',
        redirect: (context, state) => kioskLoginRedirect,
      ),
      GoRoute(
        path: '/kiosk',
        builder: (context, state) => const KioskShell(),
        routes: [
          GoRoute(
            path: 'settings',
            builder: (context, state) => const KioskSettingsScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) =>
            HomePlaceholderScreen(authSession: authSession),
      ),
    ],
  );
}
