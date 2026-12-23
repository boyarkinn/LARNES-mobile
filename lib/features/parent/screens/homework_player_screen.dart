import 'package:larnes_mobile/trainers/reading/shared/word_list.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:larnes_mobile/core/api/parent_api.dart';
import 'package:larnes_mobile/core/auth/auth_scope.dart';
import 'package:larnes_mobile/core/locale/locale_scope.dart';
import 'package:larnes_mobile/features/parent/models/parent_homework.dart';
import 'package:larnes_mobile/features/parent/widgets/homework/homework_board_step.dart';
import 'package:larnes_mobile/features/parent/widgets/parent_player_shell.dart';
import 'package:larnes_mobile/l10n/app_localizations.dart';
import 'package:larnes_mobile/l10n/l10n_extensions.dart';
import 'package:larnes_mobile/trainers/runtime/trainer_play_shell.dart';
import 'package:larnes_mobile/trainers/runtime/trainer_player.dart';
import 'package:larnes_mobile/trainers/runtime/trainer_step_chrome.dart';
import 'package:larnes_mobile/trainers/audio/trainer_error_reporter.dart';
import 'package:larnes_mobile/trainers/runtime/topic_chain_run_scope.dart';
import 'package:larnes_mobile/trainers/audio/exercise_audio_manifest.dart';
import 'package:larnes_mobile/trainers/runtime/topic_chain_resume_store.dart';

class HomeworkPlayerScreen extends StatefulWidget {
  const HomeworkPlayerScreen({
    super.key,
    required this.childId,
    required this.assignmentId,
  });

  final String childId;
  final String assignmentId;

  @override
  State<HomeworkPlayerScreen> createState() => _HomeworkPlayerScreenState();
}

class _HomeworkPlayerScreenState extends State<HomeworkPlayerScreen> {
  bool _isLoading = true;
  String? _loadError;
  ParentHomeworkPlaySnapshot? _snapshot;
  int _stepIndex = 0;
  bool _isCompleted = false;
  bool _isAdvancing = false;
  String? _advanceError;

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
          .fetchHomeworkSnapshot(
            widget.childId,
            widget.assignmentId,
            locale: locale,
          );

      if (!mounted) {
        return;
      }

      setState(() {
        _snapshot = snapshot;
        _stepIndex = snapshot.currentStepIndex;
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
          _loadError = context.l10n.parentHomeworkPlayLoadFailed;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleAdvance() async {
    final snapshot = _snapshot;
    if (snapshot == null || _isAdvancing) {
      return;
    }

    final totalSteps = snapshot.steps.length;
    final nextStepIndex = _stepIndex + 1;

    setState(() {
      _advanceError = null;
      _isAdvancing = true;
    });

    try {
      final locale = LocaleScope.read(context).localeCode;
      await AuthScope.of(context).parentApi.advanceHomeworkStep(
        childId: widget.childId,
        assignmentId: widget.assignmentId,
        nextStepIndex: nextStepIndex,
        totalSteps: totalSteps,
        locale: locale,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isAdvancing = false;
        if (nextStepIndex >= totalSteps) {
          _isCompleted = true;
        } else {
          _stepIndex = nextStepIndex;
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
          _advanceError = context.l10n.parentHomeworkPlayAdvanceFailed;
          _isAdvancing = false;
        });
      }
    }
  }

  Future<void> _exit() async {
    final owner = AuthScope.of(context).user?.id;
    if (owner != null) {
      try {
        await TopicChainResumeStore.clear(
          owner,
          context: {
            'source': 'homework',
            'childId': widget.childId,
            'assignmentId': widget.assignmentId,
          },
        );
      } catch (_) {
        // An optional navigation hint cannot prevent explicit exit.
      }
      if (!mounted) return;
    }
    final completed = _isCompleted || (_snapshot?.isCompleted ?? false);
    context.pop(completed);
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
        message: _loadError ?? l10n.parentHomeworkPlayLoadFailed,
        retryLabel: l10n.continueButton,
        onRetry: _loadSnapshot,
      );
    }

    final snapshot = _snapshot!;
    final totalSteps = snapshot.steps.length;

    if (totalSteps == 0) {
      return ParentPlayerState(
        message: l10n.parentHomeworkPlayEmpty,
        title: snapshot.title,
        actionLabel: l10n.parentHomeworkPlayBackToList,
        onAction: _exit,
      );
    }

    if (_isCompleted || _stepIndex >= totalSteps) {
      return ParentPlayerState(
        title: l10n.parentHomeworkPlayCompletedTitle,
        message: snapshot.title,
        actionLabel: l10n.parentHomeworkPlayBackToList,
        onAction: _exit,
      );
    }

    final step = snapshot.steps[_stepIndex];
    final incidentChildId = widget.childId,
        incidentAssignmentId = widget.assignmentId;
    final isLast = _stepIndex >= totalSteps - 1;
    final isInteractive = isTrainerInteractive(step.trainerKey);

    if (step.trainerKey == homeworkBoardKey) {
      return TrainerPlayShell(
        currentStep: _stepIndex + 1,
        totalSteps: totalSteps,
        menuContinueLabel: l10n.parentHomeworkPlayMenuContinue,
        menuExitLabel: l10n.parentHomeworkPlayExit,
        onExit: _exit,
        child: HomeworkBoardStep(
          key: ValueKey('${widget.childId}:${widget.assignmentId}:${step.id}'),
          assignmentId: widget.assignmentId,
          childId: widget.childId,
          step: step,
          chrome: TrainerStepChrome(
            errorMessage: _advanceError,
            finishLabel: l10n.parentHomeworkPlayFinish,
            isInteractive: false,
            isLast: isLast,
            isPending: _isAdvancing,
            nextLabel: l10n.parentHomeworkPlayNext,
            onAdvance: _isAdvancing ? null : _handleAdvance,
          ),
        ),
      );
    }

    Widget player(
      Map<String, dynamic> params,
      Map<String, dynamic>? runtimeSnapshot,
      ExerciseAudioManifest? audio,
      VoidCallback? onComplete,
    ) => TrainerPlayer(
      key: ValueKey(step.id),
      audioManifest: audio,
      onAudioIssue: (issue) {
        if (!mounted) return;
        reportNativeTrainerAudioIssue(
          api: AuthScope.of(context).parentApi,
          issue: issue,
          trainerKey: step.trainerKey,
          childId: incidentChildId,
          assignmentId: incidentAssignmentId,
          stepIndex: snapshot.steps.indexOf(step),
        );
      },
      trainerKey: step.trainerKey,
      params: params,
      resultContext: isWordListTrainerKey(step.trainerKey)
          ? {
              'source': 'homework',
              'childId': widget.childId,
              'assignmentId': widget.assignmentId,
              'stepIndex': _stepIndex,
            }
          : null,
      runtimeSnapshot: runtimeSnapshot,
      l10n: l10n,
      onComplete: onComplete,
      stepChrome: TrainerStepChrome(
        errorMessage: _advanceError,
        finishLabel: l10n.parentHomeworkPlayFinish,
        isInteractive: isInteractive,
        isLast: isLast,
        isPending: _isAdvancing,
        nextLabel: l10n.parentHomeworkPlayNext,
        onAdvance: _isAdvancing ? null : _handleAdvance,
      ),
    );

    return TrainerPlayShell(
      currentStep: _stepIndex + 1,
      totalSteps: totalSteps,
      menuContinueLabel: l10n.parentHomeworkPlayMenuContinue,
      menuExitLabel: l10n.parentHomeworkPlayExit,
      onExit: step.trainerKey == 'example-columns' ? null : _exit,
      child: step.trainerKey == 'topic-chain-flash'
          ? TopicChainRunGate(
              key: ValueKey('chain:${step.id}'),
              runContext: {
                'source': 'homework',
                'childId': widget.childId,
                'assignmentId': widget.assignmentId,
                'stepIndex': _stepIndex,
              },
              params: step.params,
              onComplete: _handleAdvance,
              builder: (params, runtimeSnapshot, audio, complete) => player(
                params,
                runtimeSnapshot,
                audio ?? step.audioManifest,
                complete,
              ),
            )
          : player(
              step.params,
              step.runtimeSnapshot,
              step.audioManifest,
              isInteractive ? _handleAdvance : null,
            ),
    );
  }
}
