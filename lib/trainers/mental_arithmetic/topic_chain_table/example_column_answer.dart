import 'package:flutter/material.dart';
import 'package:larnes_mobile/trainers/mental_arithmetic/chain_generator/types.dart';
import 'package:larnes_mobile/trainers/runtime/trainer_pause_scope.dart';
import 'package:larnes_mobile/trainers/shared/numeric_answer.dart';

class ExampleColumnAnswer extends StatefulWidget {
  const ExampleColumnAnswer({
    super.key,
    required this.index,
    required this.steps,
    required this.onCorrectChanged,
  });

  final int index;
  final List<ChainStep> steps;
  final ValueChanged<bool> onCorrectChanged;

  @override
  State<ExampleColumnAnswer> createState() => _ExampleColumnAnswerState();
}

class _ExampleColumnAnswerState extends State<ExampleColumnAnswer>
    with SingleTickerProviderStateMixin {
  static final _dropMotion = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: -3.0), weight: 13),
    TweenSequenceItem(tween: Tween(begin: -3.0, end: 2.0), weight: 12),
    TweenSequenceItem(tween: Tween(begin: 2.0, end: 0.0), weight: 19),
    TweenSequenceItem(tween: ConstantTween(0.0), weight: 56),
  ]);

  late final _drop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1650),
  );
  var _value = '';
  var _checked = false;

  int get _expected => widget.steps.fold<int>(
    0,
    (total, step) => total + (step.sign == '+' ? step.amount : -step.amount),
  );

  void _updateAnimation() {
    final animate =
        !_checked &&
        parseNumericAnswerInput(_value) != null &&
        !MediaQuery.disableAnimationsOf(context) &&
        !TrainerPauseScope.isPaused(context);
    if (animate) {
      if (!_drop.isAnimating) _drop.repeat();
    } else if (_drop.isAnimating) {
      _drop.reset();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateAnimation();
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  void _changeAnswer(String value) {
    setState(() {
      _value = value;
      _checked = false;
    });
    widget.onCorrectChanged(false);
    _updateAnimation();
  }

  void _check() {
    final parsed = parseNumericAnswerInput(_value);
    if (parsed == null) return;
    setState(() => _checked = true);
    widget.onCorrectChanged(parsed == _expected);
    _updateAnimation();
  }

  @override
  Widget build(BuildContext context) {
    final labels = switch (Localizations.localeOf(context).languageCode) {
      'ar' => (
        answer: 'الإجابة',
        check: 'تحقق',
        correct: 'صحيح',
        incorrect: 'خطأ',
      ),
      'en' => (
        answer: 'Answer',
        check: 'Check',
        correct: 'Correct',
        incorrect: 'Incorrect',
      ),
      _ => (
        answer: 'Ответ',
        check: 'Проверить',
        correct: 'Верно',
        incorrect: 'Неверно',
      ),
    };
    final parsed = parseNumericAnswerInput(_value);
    final correct = _checked && parsed != null ? parsed == _expected : null;
    final feedback = correct == null
        ? null
        : correct ? labels.correct : labels.incorrect;
    final (fill, outline, ink) = switch (correct) {
      true => (
        const Color(0xFFD7EADF),
        const Color(0xFF6C9682),
        const Color(0xFF2F654E),
      ),
      false => (
        const Color(0xFFF3DCE0),
        const Color(0xFFB27A87),
        const Color(0xFF8B4053),
      ),
      null => (
        const Color(0xFFDDD9F4),
        const Color(0xFF817AAF),
        const Color(0xFF817AAF),
      ),
    };
    final number = widget.index + 1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 36,
            child: Semantics(
              label: '${labels.answer} $number',
              child: TextField(
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  counterText: '',
                  filled: true,
                  fillColor: Colors.white,
                  hintText: labels.answer,
                ),
                keyboardType: const TextInputType.numberWithOptions(signed: true),
                maxLength: 17,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                onChanged: _changeAnswer,
                onSubmitted: (_) => _check(),
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 56,
            child: AnimatedBuilder(
              animation: _drop,
              builder: (context, child) {
                final ripple = const Interval(0.22, 0.62).transform(_drop.value);
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    if (ripple > 0 && ripple < 1)
                      Transform.scale(
                        scale: 1.0 + ripple * 0.55,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF817AAF)
                                  .withValues(alpha: (1 - ripple) * 0.55),
                              width: 2,
                            ),
                          ),
                          child: const SizedBox.square(dimension: 40),
                        ),
                      ),
                    Transform.translate(
                      offset: Offset(0, _dropMotion.evaluate(_drop)),
                      child: child,
                    ),
                  ],
                );
              },
              child: Semantics(
                label: '${labels.check} $number',
                value: feedback,
                liveRegion: feedback != null,
                child: SizedBox.square(
                  dimension: 44,
                  child: FilledButton(
                    onPressed: parsed == null ? null : _check,
                    style: FilledButton.styleFrom(
                      backgroundColor: fill,
                      disabledBackgroundColor: const Color(0xFFF1F0F5),
                      foregroundColor: ink,
                      shape: const CircleBorder(),
                      side: BorderSide(
                        color: parsed == null
                            ? const Color(0xFFD1CFDC)
                            : outline,
                      ),
                      elevation: 0,
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: correct == null
                        ? const SizedBox.shrink()
                        : Icon(correct ? Icons.check : Icons.close, size: 22),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
