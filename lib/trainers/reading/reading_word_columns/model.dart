import 'dart:math' as math;

import 'package:larnes_mobile/trainers/reading/shared/word_list.dart';
import 'package:larnes_mobile/trainers/shared/shuffled_cycle.dart';

const wordColumnsInstructions = {
  'ru':
      'Сделай глубокий вдох и читай слова, пока полностью не выдохнешь. Прочитав слово, нажми стрелку вправо. Когда воздух закончится, нажми «СТОП».',
  'en':
      'Take a deep breath and read the words until you breathe out completely. After reading a word, press the right arrow. When you run out of breath, press STOP.',
  'ar':
      'خذ نفسًا عميقًا واقرأ الكلمات حتى تخرج الهواء كله. بعد قراءة كل كلمة، اضغط على السهم المتجه إلى اليمين. عندما ينفد الهواء، اضغط على «توقف».',
};
const wordColumnsInstructionMs = 12000;
String? validateReadingWordColumnsRaw(Map<String, dynamic> raw) =>
    validateReadingWordListRaw(raw, allowMultiple: true);

/// Keep the checkpoint format of earlier versions of the trainer.
ShuffledCycle wordColumnsSequence(
  List<int> order, {
  int consumed = 0,
  int? wordIndex,
}) {
  if (order.isEmpty) throw ArgumentError('empty_word_pool');
  return ShuffledCycle(
    order: order,
    position: (wordIndex ?? consumed) % order.length,
    randomState: 0,
    consumed: consumed,
  );
}

({int wordIndex, ShuffledCycle sequence}) moveWordColumns(
  List<int> order, {
  required int consumed,
  required int wordIndex,
  required int step,
}) {
  final index = math.max(0, wordIndex + step);
  return (
    wordIndex: index,
    sequence: wordColumnsSequence(
      order,
      consumed: math.max(consumed, index),
      wordIndex: index,
    ),
  );
}
