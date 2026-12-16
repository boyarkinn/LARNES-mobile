import 'package:flutter/material.dart';
import 'package:larnes_mobile/trainers/reading/reading_vanish/model.dart';
import 'package:larnes_mobile/trainers/reading/shared/passage.dart';
import 'package:larnes_mobile/trainers/reading/shared/reading_passage_play.dart';
import 'package:larnes_mobile/trainers/reading/shared/text_passage_display.dart';
import 'package:larnes_mobile/trainers/runtime/runtime_snapshot.dart';

const readingVanishInstructionText = 'Читай, текст будет исчезать';

class ReadingVanishTrainer extends StatelessWidget {
  const ReadingVanishTrainer({
    super.key,
    required this.params,
    this.onComplete,
  });

  final Map<String, dynamic> params;
  final VoidCallback? onComplete;

  @override
  Widget build(BuildContext context) {
    final snapshot = readTrainerRuntimeSnapshot('reading-vanish', params);
    final play =
        passagePlayFromSnapshot(snapshot) ?? passagePlayFromParams(params);
    final text = play.text.isEmpty && params['source'] == 'custom'
        ? params['customText']?.toString().trim() ?? ''
        : play.text;
    final speed = readingVanishWordsPerMinute(
      (snapshot ?? params)['wordsPerMinute'],
    );
    final wordPlan = speed == null ? null : buildWordVanishPlan(text, speed);
    final units =
        wordPlan?.units ??
        (text == play.text ? play.units : buildVanishUnits(text));

    return ReadingPassagePlay(
      instruction: readingVanishInstructionText,
      trainerKey: 'reading-vanish',
      letterCount: vanishLetterCount(units),
      letterPauseMs: play.letterPauseMs,
      letterStepEnds: wordPlan?.stepEnds,
      onComplete: onComplete,
      resetToken: '$text|${play.letterPauseMs}|$speed',
      scene: (hiddenOrder) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: TextPassageDisplay(
          key: ValueKey(text),
          hiddenOrder: hiddenOrder,
          units: units,
          followReading: true,
          centered: true,
        ),
      ),
    );
  }
}
