import 'package:larnes_mobile/trainers/reading/shared/passage.dart';

const readingVanishMinWordsPerMinute = 1;
const readingVanishMaxWordsPerMinute = 600;

final _wordPattern = RegExp(
  r"[\p{L}\p{N}][\p{L}\p{M}\p{N}]*(?:[-‑'’][\p{L}\p{N}][\p{L}\p{M}\p{N}]*)*",
  unicode: true,
);
final _letterOrNumber = RegExp(r'[\p{L}\p{N}]', unicode: true);

int? readingVanishWordsPerMinute(Object? raw) {
  final value = num.tryParse('$raw');
  if (value == null ||
      value < readingVanishMinWordsPerMinute ||
      value > readingVanishMaxWordsPerMinute ||
      !value.isFinite ||
      value != value.toInt()) {
    return null;
  }
  return value.toInt();
}

({List<VanishUnit> units, List<Duration> stepEnds}) buildWordVanishPlan(
  String text,
  int wordsPerMinute,
) {
  final units = buildVanishUnits(text, hasOwnStep: _letterOrNumber.hasMatch);
  final wordMicros = Duration.microsecondsPerMinute / wordsPerMinute;
  final stepEnds = <Duration>[];
  var unitIndex = 0;
  var offset = 0;
  var wordIndex = 0;

  for (final word in _wordPattern.allMatches(text)) {
    while (unitIndex < units.length && offset < word.end) {
      offset += units[unitIndex].grapheme.length;
      unitIndex += 1;
    }
    final lastStep = units[unitIndex - 1].order;
    final firstStep = stepEnds.length;
    final stepCount = lastStep - firstStep;
    if (stepCount == 0) continue;
    for (var step = firstStep + 1; step <= lastStep; step += 1) {
      final end = (wordIndex + (step - firstStep) / stepCount) * wordMicros;
      stepEnds.add(Duration(microseconds: end.round()));
    }
    wordIndex += 1;
  }

  if (stepEnds.isEmpty && units.isNotEmpty) stepEnds.add(Duration.zero);
  return (units: units, stepEnds: stepEnds);
}
