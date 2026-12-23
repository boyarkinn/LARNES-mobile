import 'package:larnes_mobile/trainers/reading/shared/word_list.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:larnes_mobile/core/api/parent_api.dart';
import 'package:larnes_mobile/core/auth/auth_scope.dart';
import 'package:larnes_mobile/core/locale/locale_scope.dart';
import 'package:larnes_mobile/features/parent/models/parent_program.dart';
import 'package:larnes_mobile/features/parent/widgets/parent_player_shell.dart';
import 'package:larnes_mobile/l10n/app_localizations.dart';
import 'package:larnes_mobile/l10n/l10n_extensions.dart';
import 'package:larnes_mobile/trainers/runtime/trainer_play_shell.dart';
import 'package:larnes_mobile/trainers/runtime/trainer_player.dart';
import 'package:larnes_mobile/trainers/runtime/trainer_step_chrome.dart';
import 'package:larnes_mobile/trainers/audio/trainer_error_reporter.dart';
import 'package:uuid/uuid.dart';

class ProgramPlayerScreen extends StatefulWidget {
  const ProgramPlayerScreen({
    super.key,
    required this.childId,
    required this.programId,
  });

  final String childId;
  final String programId;

  @override
  State<ProgramPlayerScreen> createState() => _ProgramPlayerScreenState();
}

class _ProgramPlayerScreenState extends State<ProgramPlayerScreen> {
  bool _isLoading = true;
  String? _loadError;
  ParentProgramPlaySnapshot? _snapshot;
  int _stepIndex = 0;
  bool _isCompleted = false;
  bool _isAdvancing = false;
  String? _advanceError;
  final Map<String, String> _resultLaunchIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadSnapshot();
      }
    });
  }

  Future<void> _loadSnapshot() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final locale = LocaleScope.read(context).localeCode;
      final snapshot = await AuthScope.of(context).parentApi
          .fetchProgramSnapshot(
            widget.childId,
            widget.programId,
            locale: locale,
          );

      if (!mounted) {
        return;
      }

      setState(() {
        _snapshot = snapshot;
        _stepIndex = 0;
        _isCompleted = snapshot.isCompleted;
        _isLoading = false;
      });
    } on ParentApiException catch (error) {
      if (mounted) {
        setState(() {
          _loadError = error.message;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadError = context.l10n.parentProgramPlayLoadFailed;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleAdvance() async {
    final snapshot = _snapshot;
    final step = snapshot?.steps.elementAtOrNull(_stepIndex);
    if (snapshot == null || step == null || _isAdvancing) {
      return;
    }

    setState(() {
      _advanceError = null;
    });

    if (!step.isLastInLesson) {
      setState(() {
        _stepIndex += 1;
      });
      return;
    }

    setState(() {
      _isAdvancing = true;
    });

    try {
      final locale = LocaleScope.read(context).localeCode;
      final result = await AuthScope.of(context).parentApi
          .completeProgramLesson(
            childId: widget.childId,
            programId: widget.programId,
            topicOrdinal: step.topicOrdinal,
            lessonOrdinal: step.lessonOrdinal,
            locale: locale,
          );

      if (!mounted) {
        return;
      }

      setState(() {
        _isAdvancing = false;
        if (result.isProgramCompleted || step.isLastInProgram) {
          _isCompleted = true;
        } else {
          _stepIndex += 1;
        }
      });
    } on ParentApiException catch (error) {
      if (mounted) {
        setState(() {
          _advanceError = error.message;
          _isAdvancing = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _advanceError = context.l10n.parentProgramPlayCompleteFailed;
          _isAdvancing = false;
        });
      }
    }
  }

  void _exit() {
    context.pop(_isCompleted || (_snapshot?.isCompleted ?? false));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        _exit();
      },
      child: _buildContent(l10n),
    );
  }

  Widget _buildContent(AppLocalizations l10n) {
    if (_isLoading) {
      return const ParentPlayerLoading();
    }

    if (_loadError != null || _snapshot == null) {
      return ParentPlayerError(
        message: _loadError ?? l10n.parentProgramPlayLoadFailed,
        retryLabel: l10n.continueButton,
        onRetry: _loadSnapshot,
      );
    }

    final snapshot = _snapshot!;
    if (snapshot.contentBankError != null) {
      return ParentPlayerError(
        message: snapshot.contentBankError!,
        retryLabel: l10n.continueButton,
        onRetry: _loadSnapshot,
      );
    }

    if (snapshot.steps.isEmpty && !_isCompleted) {
      final message =
          snapshot.unavailableReason ==
              ParentProgramUnavailableReason.emptyLesson
          ? l10n.parentProgramPlayEmptyLesson(
              snapshot.topicOrdinal,
              snapshot.lessonOrdinal,
            )
          : l10n.parentProgramPlayEmptyProgram;

      return ParentPlayerState(
        message: message,
        actionLabel: l10n.parentProgramPlayBackToHub,
        onAction: _exit,
      );
    }

    if (_isCompleted || _stepIndex >= snapshot.steps.length) {
      return ParentPlayerState(
        title: l10n.parentProgramPlayCompletedTitle,
        message: snapshot.title,
        actionLabel: l10n.parentProgramPlayBackToHub,
        onAction: _exit,
      );
    }

    final step = snapshot.steps[_stepIndex];
    final totalSteps = snapshot.steps.length;
    final isInteractive = isTrainerInteractive(step.trainerKey);

    return TrainerPlayShell(
      currentStep: _stepIndex + 1,
      totalSteps: totalSteps,
      menuContinueLabel: l10n.parentProgramPlayMenuContinue,
      menuExitLabel: l10n.parentProgramPlayExit,
      onExit: step.trainerKey == 'example-columns' ? null : _exit,
      child: TrainerPlayer(
        key: ValueKey(step.id),
        resultContext: isWordListTrainerKey(step.trainerKey)
            ? {
                'source': 'direct',
                'childId': widget.childId,
                'launchId': _resultLaunchIds.putIfAbsent(
                  step.id,
                  const Uuid().v4,
                ),
              }
            : null,
        audioManifest: step.audioManifest,
        runtimeSnapshot: step.runtimeSnapshot,
        onAudioIssue: (issue) {
          if (!mounted) return;
          reportNativeTrainerAudioIssue(
            api: AuthScope.of(context).parentApi,
            issue: issue,
            trainerKey: step.trainerKey,
          );
        },
        trainerKey: step.trainerKey,
        params: step.params,
        l10n: l10n,
        onComplete: isInteractive ? _handleAdvance : null,
        stepChrome: TrainerStepChrome(
          errorMessage: _advanceError,
          finishLabel: l10n.parentProgramPlayFinish,
          isInteractive: isInteractive,
          isLast: step.isLastInProgram,
          isPending: _isAdvancing,
          nextLabel: l10n.parentProgramPlayNext,
          onAdvance: _isAdvancing ? null : _handleAdvance,
        ),
      ),
    );
  }
}
