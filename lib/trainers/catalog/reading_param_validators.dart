import 'package:larnes_mobile/trainers/reading/shared/text_passage_model.dart';
import 'package:larnes_mobile/trainers/reading/shared/passage.dart';
import 'package:larnes_mobile/trainers/reading/shared/content_bank.dart';
import 'package:larnes_mobile/trainers/reading/shared/word_list.dart';
import 'package:larnes_mobile/trainers/catalog/validate_trainer_params_result.dart';
import 'package:larnes_mobile/trainers/reading/letter_first_by_sound/letter_first_by_sound_model.dart'
    hide maxLetterChoices;
import 'package:larnes_mobile/trainers/reading/letter_guide_model.dart';
import 'package:larnes_mobile/trainers/reading/letter_model.dart';
import 'package:larnes_mobile/trainers/reading/reading_word_rules.dart';
import 'package:larnes_mobile/trainers/reading/reading_blocks/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_tree/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_flash/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_fixation/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_diagonal/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_reread/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_echo/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_phrases/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_find_span/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_word_columns/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_cloze/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_story_order/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_main_idea/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_anagram/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_word_maze/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_grid_mask/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_snake/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_line_pace/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_vanish/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_noisy_text/model.dart';
import 'package:larnes_mobile/trainers/reading/reading_pace_track/reading_pace_track_trainer.dart';
import 'package:larnes_mobile/trainers/reading/reading_shutter/model.dart';
import 'package:larnes_mobile/trainers/reading/schulte_table/definition.dart';
import 'package:larnes_mobile/trainers/reading/schulte_table/model.dart';
import 'package:larnes_mobile/trainers/reading/stroop_colors/definition.dart';
import 'package:larnes_mobile/trainers/reading/wedge_tables/definition.dart';
import 'package:larnes_mobile/trainers/reading/zaitsev_catalog.dart';
import 'package:larnes_mobile/trainers/shared/param_coerce.dart';

ValidateTrainerParamsResult _fail(String message) {
  return ValidateTrainerParamsResult.failure(message);
}

const _russianLetterMessage = 'Укажите одну русскую букву (А–Я, без Ё).';
const _practiceLettersMessage =
    'Укажите хотя бы одну русскую букву (А–Я, без Ё), через запятую.';

ValidateTrainerParamsResult _validateSingleLetterField(
  Map<String, dynamic> raw, {
  bool requireRussian = true,
}) {
  final letterRaw = raw['letter'];
  if (letterRaw is! String ||
      letterRaw.trim().isEmpty ||
      letterRaw.trim().length > 8) {
    return _fail('Некорректные параметры.');
  }
  if (requireRussian && !isRussianLetterWithoutYo(letterRaw)) {
    return _fail(_russianLetterMessage);
  }
  return ValidateTrainerParamsResult.success({});
}

ValidateTrainerParamsResult _withLetterCase(
  Map<String, dynamic> raw,
  Map<String, dynamic> params,
) {
  final letterCase = parseLetterCase(raw['letterCase']);
  if (letterCase == null) {
    return _fail('Некорректные параметры.');
  }
  return ValidateTrainerParamsResult.success({
    ...params,
    'letterCase': letterCase,
  });
}

ValidateTrainerParamsResult validateLetterFindTapParams(
  Map<String, dynamic> raw,
) {
  final letterResult = _validateSingleLetterField(raw);
  if (!letterResult.ok) {
    return letterResult;
  }
  final targetCount = coerceInt(raw['targetCount']);
  final distractorCount = coerceInt(raw['distractorCount']);
  if (targetCount == null || targetCount < 1 || targetCount > 9) {
    return _fail('Некорректные параметры.');
  }
  if (distractorCount == null || distractorCount < 0 || distractorCount > 30) {
    return _fail('Некорректные параметры.');
  }
  if (!canFitLetterField(targetCount, distractorCount)) {
    return _fail(
      'Слишком много букв на экране (максимум $maxLetterFieldTokens).',
    );
  }
  final letterCaseResult = _withLetterCase(raw, {
    'letter': normalizeTargetLetter(raw['letter'] as String),
    'targetCount': targetCount,
    'distractorCount': distractorCount,
  });
  return letterCaseResult;
}

ValidateTrainerParamsResult validateLetterFindBySoundParams(
  Map<String, dynamic> raw,
) {
  final practiceRaw = raw['practiceLetters'];
  final legacyLetter = raw['letter'];
  final source = (practiceRaw is String && practiceRaw.trim().isNotEmpty)
      ? practiceRaw
      : (legacyLetter is String ? legacyLetter : '');
  if (source.trim().isEmpty || source.trim().length > 64) {
    return _fail('Некорректные параметры.');
  }
  final practiceLetters = parsePracticeLetters(source);
  if (practiceLetters.isEmpty ||
      practiceLetters.length > maxPracticeLettersNameAloud) {
    return _fail(_practiceLettersMessage);
  }
  final distractorCount = coerceInt(raw['distractorCount']);
  if (distractorCount == null || distractorCount < 0 || distractorCount > 30) {
    return _fail('Некорректные параметры.');
  }
  if (!canFitSoundFindField(distractorCount)) {
    return _fail(
      'Слишком много букв на экране (максимум $maxLetterFieldTokens).',
    );
  }
  return _withLetterCase(raw, {
    'distractorCount': distractorCount,
    'practiceLetters': formatPracticeLetters(practiceLetters),
  });
}

ValidateTrainerParamsResult validateLetterTraceParams(
  Map<String, dynamic> raw,
) {
  final letterResult = _validateSingleLetterField(raw);
  if (!letterResult.ok) {
    return letterResult;
  }
  return _withLetterCase(raw, {
    'letter': normalizeTargetLetter(raw['letter'] as String),
  });
}

ValidateTrainerParamsResult validateLetterHalfDrawParams(
  Map<String, dynamic> raw,
) {
  return validateLetterTraceParams(raw);
}

ValidateTrainerParamsResult validateLetterColorParams(
  Map<String, dynamic> raw,
) {
  return validateLetterTraceParams(raw);
}

ValidateTrainerParamsResult validateLetterCaseColorParams(
  Map<String, dynamic> raw,
) {
  final letterResult = _validateSingleLetterField(raw);
  if (!letterResult.ok) {
    return letterResult;
  }
  return ValidateTrainerParamsResult.success({
    'letter': normalizeTargetLetter(raw['letter'] as String),
  });
}

ValidateTrainerParamsResult validateLetterConnectDotsParams(
  Map<String, dynamic> raw,
) {
  final letterResult = _validateSingleLetterField(raw);
  if (!letterResult.ok) {
    return letterResult;
  }
  final dotMode = raw['dotMode']?.toString() ?? 'free';
  if (!dotModeValues.contains(dotMode)) {
    return _fail('Некорректные параметры.');
  }
  return _withLetterCase(raw, {
    'dotMode': dotMode,
    'letter': normalizeTargetLetter(raw['letter'] as String),
  });
}

ValidateTrainerParamsResult validateLetterBuildParams(
  Map<String, dynamic> raw,
) {
  final letterResult = _validateSingleLetterField(raw, requireRussian: false);
  if (!letterResult.ok) {
    return letterResult;
  }
  final letterRaw = (raw['letter'] as String).trim();
  final letter = normalizeDrawShowLetter(letterRaw);
  if (letterRaw.length != 1 || !isSupportedBuildLetter(letter)) {
    return _fail('Для этой буквы пока нет палочек в каталоге.');
  }
  return _withLetterCase(raw, {'letter': letter});
}

ValidateTrainerParamsResult validateLetterDrawShowParams(
  Map<String, dynamic> raw,
) {
  final letterRaw = raw['letter'];
  if (letterRaw is! String ||
      letterRaw.trim().isEmpty ||
      letterRaw.trim().length > 8) {
    return _fail('Некорректные параметры.');
  }
  final rounds = coerceInt(raw['rounds']) ?? 1;
  if (rounds < 1 || rounds > 5) {
    return _fail('Некорректные параметры.');
  }
  final letter = normalizeDrawShowLetter(letterRaw);
  if (!isSupportedDrawShowLetter(letter)) {
    return _fail('Для этой буквы пока нет графического образа.');
  }
  return _withLetterCase(raw, {'letter': letter, 'rounds': rounds});
}

ValidateTrainerParamsResult validateLetterCompleteParams(
  Map<String, dynamic> raw,
) {
  final letterResult = _validateSingleLetterField(raw);
  if (!letterResult.ok) {
    return letterResult;
  }
  final letter = normalizeTargetLetter(raw['letter'] as String);
  if (!isCompletableLetter(letter)) {
    return _fail(
      'Букву «$letter» пока нельзя дописать (нужно минимум 2 штриха).',
    );
  }
  final missingSegment = normalizeMissingSegmentParam(
    raw['missingSegment'] ?? 'random',
  );
  if (!isValidMissingSegment(letter, missingSegment)) {
    return _fail('Укажите номер штриха от 0 или random.');
  }
  return _withLetterCase(raw, {
    'letter': letter,
    'missingSegment': missingSegment,
  });
}

ValidateTrainerParamsResult validateLetterOrientationPickParams(
  Map<String, dynamic> raw,
) {
  final letterResult = _validateSingleLetterField(raw);
  if (!letterResult.ok) {
    return letterResult;
  }
  final entityCount = coerceInt(raw['entityCount']) ?? 4;
  if (entityCount < 4 || entityCount > 6) {
    return _fail('Некорректные параметры.');
  }
  final letter = normalizeTargetLetter(raw['letter'] as String);
  if (!isOrientationPickableLetter(letter)) {
    return _fail(
      'Букву «$letter» пока нельзя использовать (поворот не отличим от эталона).',
    );
  }
  return _withLetterCase(raw, {'entityCount': entityCount, 'letter': letter});
}

ValidateTrainerParamsResult validateLetterOddOneOutParams(
  Map<String, dynamic> raw,
) {
  final letterResult = _validateSingleLetterField(raw);
  if (!letterResult.ok) {
    return letterResult;
  }
  final letterCount = coerceInt(raw['letterCount']) ?? 10;
  if (letterCount < 6 || letterCount > 12) {
    return _fail('Некорректные параметры.');
  }
  final letter = normalizeTargetLetter(raw['letter'] as String);
  final oddRaw = raw['oddLetter'] ?? 'random';
  final oddLetter = oddRaw == 'random'
      ? 'random'
      : normalizeTargetLetter(oddRaw.toString());
  if (oddLetter != 'random' &&
      !isRussianLetterWithoutYo(oddLetter.toString())) {
    return _fail('Укажите одну русскую букву (А–Я, без Ё) или random.');
  }
  if (!isValidOddLetterParam(letter, oddLetter)) {
    return _fail('Лишняя буква должна отличаться от основной.');
  }
  return _withLetterCase(raw, {
    'letter': letter,
    'letterCount': letterCount,
    'oddLetter': oddLetter,
  });
}

ValidateTrainerParamsResult validateLetterFirstBySoundParams(
  Map<String, dynamic> raw,
) {
  final contentError = validateReadingContentSelection(raw);
  if (contentError != null) return _fail(contentError);
  final practiceRaw = raw['practiceLetters']?.toString();
  if (practiceRaw != null &&
      practiceRaw.trim().isNotEmpty &&
      parsePracticeLetters(practiceRaw).isEmpty) {
    return _fail(
      'Укажите русские буквы, для которых есть слова в банке, через запятую.',
    );
  }
  final practiceLetters = resolveFirstBySoundPracticeLetters(practiceRaw);
  if (practiceLetters.isEmpty ||
      practiceLetters.length > maxFirstBySoundPracticeLetters) {
    return _fail(
      'Укажите русские буквы, для которых есть слова в банке, через запятую.',
    );
  }
  final distractorCount = coerceInt(raw['distractorCount']) ?? 3;
  if (distractorCount < 0 || distractorCount > 7) {
    return _fail('Некорректные параметры.');
  }
  if (!canFitFirstBySoundChoices(distractorCount)) {
    return _fail(
      'Слишком много кнопок с буквами (максимум $maxLetterChoices).',
    );
  }
  final rounds = coerceInt(raw['rounds']) ?? defaultFirstBySoundRounds;
  if (rounds < minFirstBySoundRounds || rounds > maxFirstBySoundRounds) {
    return _fail('Некорректные параметры.');
  }
  return _withLetterCase(raw, {
    'distractorCount': distractorCount,
    'practiceLetters': formatPracticeLetters(practiceLetters),
    'rounds': rounds,
  });
}

ValidateTrainerParamsResult validateLetterWordLinkParams(
  Map<String, dynamic> raw,
) {
  final contentError = validateReadingContentSelection(raw);
  if (contentError != null) return _fail(contentError);
  final entityCount = coerceInt(raw['entityCount']) ?? 4;
  if (entityCount < minWordLinkItems || entityCount > maxWordLinkItems) {
    return _fail('Некорректные параметры.');
  }
  final letterCase = parseLetterCase(raw['letterCase']);
  final wordCase = parseLetterCase(raw['wordCase']);
  if (letterCase == null || wordCase == null) {
    return _fail('Некорректные параметры.');
  }
  final letter = normalizeTargetLetter((raw['letter'] ?? 'А').toString());
  return ValidateTrainerParamsResult.success({
    'entityCount': entityCount,
    'letter': letter,
    'letterCase': letterCase,
    'wordCase': wordCase,
  });
}

ValidateTrainerParamsResult validateLetterPlaceInWordParams(
  Map<String, dynamic> raw,
) {
  final contentError = validateReadingContentSelection(raw);
  if (contentError != null) return _fail(contentError);
  final practiceRaw = raw['practiceLetters'];
  if (practiceRaw is! String ||
      practiceRaw.trim().isEmpty ||
      practiceRaw.trim().length > 64) {
    return _fail('Некорректные параметры.');
  }
  final practiceLetters = parseFillGapPracticeLetters(practiceRaw);
  if (practiceLetters.isEmpty) {
    return _fail(
      'Укажите хотя бы одну русскую букву (А–Я, включая Ё), через запятую.',
    );
  }
  final distractorCount = coerceInt(raw['distractorCount']) ?? 3;
  final entityCount = coerceInt(raw['entityCount']) ?? 1;
  if (distractorCount < 0 || distractorCount > 12) {
    return _fail('Некорректные параметры.');
  }
  if (entityCount < 1 || entityCount > maxEntityCount) {
    return _fail('Некорректные параметры.');
  }
  if (!canFitLetterPool(entityCount, distractorCount)) {
    return _fail('Слишком много букв в лотке (максимум $maxPoolLetters).');
  }
  final letterCase = parseLetterCase(raw['letterCase']);
  final wordCase = parseLetterCase(raw['wordCase']);
  if (letterCase == null || wordCase == null) {
    return _fail('Некорректные параметры.');
  }
  return ValidateTrainerParamsResult.success({
    'distractorCount': distractorCount,
    'entityCount': entityCount,
    'letterCase': letterCase,
    'practiceLetters': formatPracticeLetters(practiceLetters),
    'wordCase': wordCase,
  });
}

ValidateTrainerParamsResult validateLetterCaseMatchParams(
  Map<String, dynamic> raw,
) {
  final practiceRaw = raw['practiceLetters'];
  if (practiceRaw is! String ||
      practiceRaw.trim().isEmpty ||
      practiceRaw.trim().length > 64) {
    return _fail('Некорректные параметры.');
  }
  final practiceLetters = parsePracticeLetters(practiceRaw);
  if (practiceLetters.isEmpty) {
    return _fail(_practiceLettersMessage);
  }
  final pairCount = coerceInt(raw['pairCount']) ?? 3;
  if (pairCount < minPairCount || pairCount > maxPairCount) {
    return _fail('Некорректные параметры.');
  }
  if (!canUsePairCount(practiceLetters, pairCount)) {
    return _fail(
      'Нужно $pairCount пар, но доступно букв: ${practiceLetters.length} (максимум $maxPairCount).',
    );
  }
  return ValidateTrainerParamsResult.success({
    'pairCount': pairCount,
    'practiceLetters': formatPracticeLetters(practiceLetters),
  });
}

ValidateTrainerParamsResult validateLetterGridMatchParams(
  Map<String, dynamic> raw,
) {
  final practiceRaw = raw['practiceLetters'];
  if (practiceRaw is! String ||
      practiceRaw.trim().isEmpty ||
      practiceRaw.trim().length > 64) {
    return _fail('Некорректные параметры.');
  }
  final practiceLetters = parsePracticeLetters(practiceRaw);
  if (practiceLetters.isEmpty) {
    return _fail(_practiceLettersMessage);
  }
  final filledCount =
      coerceInt(raw['filledCount']) ?? coerceInt(raw['entityCount']) ?? 4;
  final gridSize = coerceInt(raw['gridSize']) ?? coerceInt(raw['digit']) ?? 3;
  if (!isValidGridSize(gridSize)) {
    return _fail('Размер сетки: 2 или 3.');
  }
  if (!isValidFilledCount(gridSize, filledCount)) {
    return _fail(
      'Ячеек с буквами: от $minGridFilledCount до ${getMaxFilledCount(gridSize)}.',
    );
  }
  final letterCase = parseLetterCase(raw['letterCase']);
  if (letterCase == null) {
    return _fail('Некорректные параметры.');
  }
  return ValidateTrainerParamsResult.success({
    'filledCount': filledCount,
    'gridSize': gridSize,
    'letterCase': letterCase,
    'practiceLetters': formatPracticeLetters(practiceLetters),
  });
}

ValidateTrainerParamsResult validateLetterNameAloudParams(
  Map<String, dynamic> raw,
) {
  final practiceRaw = raw['practiceLetters'];
  if (practiceRaw is! String ||
      practiceRaw.trim().isEmpty ||
      practiceRaw.trim().length > 64) {
    return _fail('Некорректные параметры.');
  }
  final practiceLetters = parsePracticeLetters(practiceRaw);
  if (practiceLetters.isEmpty ||
      practiceLetters.length > maxPracticeLettersNameAloud) {
    return _fail(_practiceLettersMessage);
  }
  final displaySeconds = coerceInt(raw['displaySeconds']) ?? 3;
  if (displaySeconds < 2 || displaySeconds > 8) {
    return _fail('Некорректные параметры.');
  }
  final letterCase = parseLetterCase(raw['letterCase']);
  if (letterCase == null) {
    return _fail('Некорректные параметры.');
  }
  return ValidateTrainerParamsResult.success({
    'displaySeconds': displaySeconds,
    'letterCase': letterCase,
    'practiceLetters': formatPracticeLetters(practiceLetters),
  });
}

ValidateTrainerParamsResult validateLetterMarqueeTapParams(
  Map<String, dynamic> raw,
) {
  final practiceRaw = raw['practiceLetters'];
  if (practiceRaw is! String ||
      practiceRaw.trim().isEmpty ||
      practiceRaw.trim().length > 64) {
    return _fail('Некорректные параметры.');
  }
  final practiceLetters = parsePracticeLetters(practiceRaw);
  if (practiceLetters.isEmpty) {
    return _fail(_practiceLettersMessage);
  }
  final targetCount = coerceInt(raw['targetCount']) ?? 5;
  if (targetCount < 1 || targetCount > 20) {
    return _fail('Некорректные параметры.');
  }
  final speed = raw['speed']?.toString() ?? 'medium';
  if (!marqueeSpeedValues.contains(speed)) {
    return _fail('Некорректные параметры.');
  }
  final letterCase = parseLetterCase(raw['letterCase']);
  if (letterCase == null) {
    return _fail('Некорректные параметры.');
  }
  return ValidateTrainerParamsResult.success({
    'letterCase': letterCase,
    'practiceLetters': formatPracticeLetters(practiceLetters),
    'speed': speed,
    'targetCount': targetCount,
  });
}

ValidateTrainerParamsResult validateStroopColorsParams(
  Map<String, dynamic> raw,
) {
  final wordCount = coerceInt(raw['wordCount']) ?? kStroopWordCountDefault;
  final displaySeconds =
      coerceDouble(raw['displaySeconds']) ?? kStroopDisplaySecondsDefault;

  if (wordCount < kStroopWordCountMin || wordCount > kStroopWordCountMax) {
    return _fail('Некорректные параметры.');
  }
  if (displaySeconds < kStroopDisplaySecondsMin ||
      displaySeconds > kStroopDisplaySecondsMax) {
    return _fail('Некорректные параметры.');
  }

  return ValidateTrainerParamsResult.success({
    'displaySeconds': displaySeconds,
    'wordCount': wordCount,
  });
}

String? _parseSchulteChoice(
  dynamic value,
  List<String> allowed,
  String fallback,
) {
  if (value == null || '$value'.isEmpty) {
    return fallback;
  }
  final text = '$value';
  if (allowed.contains(text)) {
    return text;
  }
  return null;
}

ValidateTrainerParamsResult validateSchulteTableParams(
  Map<String, dynamic> raw,
) {
  final rounds = coerceInt(raw['rounds']) ?? kSchulteRoundsDefault;
  final gridSize =
      coerceInt(raw['gridSize']) ??
      coerceInt(raw['digit']) ??
      kSchulteGridSizeDefault;
  final category = _parseSchulteChoice(
    raw['category'] ?? raw['wordSlug'],
    kSchulteCategoryValues,
    kSchulteCategoryDefault,
  );
  final order = _parseSchulteChoice(
    raw['order'] ?? raw['missingSegment'],
    kSchulteOrderValues,
    kSchulteOrderDefault,
  );
  final symbolOrientation = _parseSchulteChoice(
    raw['symbolOrientation'] ?? raw['wordCase'],
    kSchulteOrientationValues,
    kSchulteOrientationDefault,
  );
  final centerDot = coerceBool(raw['centerDot'] ?? raw['value2']) ?? false;
  final showFound = coerceBool(raw['showFound'] ?? raw['value3']) ?? false;

  if (rounds < kSchulteRoundsMin || rounds > kSchulteRoundsMax) {
    return _fail('Некорректные параметры.');
  }
  if (gridSize < kSchulteGridSizeMin || gridSize > kSchulteGridSizeMax) {
    return _fail('Некорректные параметры.');
  }
  if (category == null || order == null || symbolOrientation == null) {
    return _fail('Некорректные параметры.');
  }
  if (category == 'letters' && gridSize > kSchulteLettersGridSizeMax) {
    return _fail(
      'Для букв размер сетки не больше $kSchulteLettersGridSizeMax×$kSchulteLettersGridSizeMax.',
    );
  }

  return ValidateTrainerParamsResult.success({
    'category': category,
    'centerDot': centerDot,
    'gridSize': gridSize,
    'order': order,
    'rounds': rounds,
    'showFound': showFound,
    'symbolOrientation': symbolOrientation,
  });
}

ValidateTrainerParamsResult validateWedgeTablesParams(
  Map<String, dynamic> raw,
) {
  final rounds = coerceInt(raw['rounds']) ?? kWedgeRoundsDefault;
  final rowCount =
      coerceInt(raw['rowCount']) ??
      coerceInt(raw['digit']) ??
      kWedgeRowCountDefault;
  final displaySeconds =
      coerceDouble(raw['displaySeconds']) ?? kWedgeDisplaySecondsDefault;
  final category = _parseSchulteChoice(
    raw['category'] ?? raw['wordSlug'],
    kWedgeCategoryValues,
    kWedgeCategoryDefault,
  );
  final orientation = _parseSchulteChoice(
    raw['orientation'] ?? raw['missingSegment'],
    kWedgeOrientationValues,
    kWedgeOrientationDefault,
  );

  if (rounds < kWedgeRoundsMin || rounds > kWedgeRoundsMax) {
    return _fail('Некорректные параметры.');
  }
  if (!kWedgeRowCounts.contains(rowCount)) {
    return _fail('Число строк: 5, 10, … 50.');
  }
  if (displaySeconds < kWedgeDisplaySecondsMin ||
      displaySeconds > kWedgeDisplaySecondsMax) {
    return _fail('Некорректные параметры.');
  }
  if (category == null || orientation == null) {
    return _fail('Некорректные параметры.');
  }

  return ValidateTrainerParamsResult.success({
    'category': category,
    'displaySeconds': displaySeconds,
    'orientation': orientation,
    'rounds': rounds,
    'rowCount': rowCount,
  });
}

ValidateTrainerParamsResult validateReadingShutterParams(
  Map<String, dynamic> raw,
) {
  final error =
      validateReadingShutterRaw(raw) ??
      validateReadingContentSelection(raw, singleText: true);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'source': 'bank',
    'contentBank': raw['contentBank'],
    'edge': raw['edge'] == 'top' ? 'top' : 'bottom',
    'disappearance': raw['disappearance'] == 'on' ? 'on' : 'off',
    'letterPauseMs': int.tryParse('${raw['letterPauseMs'] ?? 180}') ?? 180,
  });
}

Map<String, dynamic> _passageSuccess(Map<String, dynamic> raw) {
  final play = passagePlayFromParams(raw);
  return {
    'customText': raw['source'] == 'custom'
        ? raw['customText']?.toString().trim() ?? ''
        : '',
    'letterPauseMs': play.letterPauseMs,
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
    'source': raw['source'] == 'custom' ? 'custom' : 'bank',
  };
}

ValidateTrainerParamsResult validateReadingVanishParams(
  Map<String, dynamic> raw,
) {
  final error = validatePassageAssignment(raw);
  if (error != null) return _fail(error);
  final speed = readingVanishWordsPerMinute(raw['wordsPerMinute']);
  if (raw['wordsPerMinute'] != null && speed == null) {
    return _fail('Укажите скорость от $readingVanishMinWordsPerMinute '
        'до $readingVanishMaxWordsPerMinute слов в минуту.');
  }
  return ValidateTrainerParamsResult.success({
    ..._passageSuccess(raw),
    if (speed != null) 'wordsPerMinute': speed,
  });
}

ValidateTrainerParamsResult validateReadingUpsideDownParams(
  Map<String, dynamic> raw,
) {
  final error = validateTextPassageParams(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success(textPassageParams(raw));
}

ValidateTrainerParamsResult validateReadingPaceTrackParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingPaceTrackRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    ..._passageSuccess(raw),
    'track': readingPaceTrackOf(raw),
  });
}

ValidateTrainerParamsResult validateReadingNoisyTextParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingNoisyTextRaw(raw);
  if (error != null) return _fail(error);
  final plan = readingNoisyTextPlanFromParams(raw);
  return ValidateTrainerParamsResult.success({
    ..._passageSuccess(raw),
    'noise': plan.noise,
  });
}

ValidateTrainerParamsResult validateReadingPointerParams(
  Map<String, dynamic> raw,
) {
  final error = validatePassageAssignment(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success(_passageSuccess(raw));
}

ValidateTrainerParamsResult validateReadingBlocksParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingBlocksRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'customText': raw['source'] == 'custom'
        ? raw['customText']?.toString().trim() ?? ''
        : '',
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
    'source': raw['source'] == 'custom' ? 'custom' : 'bank',
    'wordsPerLine': readingBlocksWordsPerLine(raw['wordsPerLine']),
  });
}

ValidateTrainerParamsResult validateReadingTreeParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingTreeRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'customText': raw['source'] == 'custom'
        ? raw['customText']?.toString().trim() ?? ''
        : '',
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
    'source': raw['source'] == 'custom' ? 'custom' : 'bank',
  });
}

ValidateTrainerParamsResult validateReadingFlashParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingFlashRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'customText': raw['source'] == 'custom'
        ? raw['customText']?.toString().trim() ?? ''
        : '',
    'flashDurationMs': readingFlashDurationMs(raw['flashDurationMs']),
    'flashKind': readingFlashKind(raw['flashKind']),
    'flashShows': readingFlashShows(raw['flashShows']),
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
    'source': raw['source'] == 'custom' ? 'custom' : 'bank',
  });
}

ValidateTrainerParamsResult validateReadingFixationParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingFixationRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'customText': raw['source'] == 'custom'
        ? raw['customText']?.toString().trim() ?? ''
        : '',
    'fixationFragment': readingFixationFragment(raw['fixationFragment']),
    'fixationPauseMs': readingFixationPauseMs(raw['fixationPauseMs']),
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
    'source': raw['source'] == 'custom' ? 'custom' : 'bank',
  });
}

ValidateTrainerParamsResult validateReadingDiagonalParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingDiagonalRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'customText': raw['source'] == 'custom'
        ? raw['customText']?.toString().trim() ?? ''
        : '',
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
    'source': raw['source'] == 'custom' ? 'custom' : 'bank',
  });
}

ValidateTrainerParamsResult validateReadingRereadParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingRereadRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'customText': raw['source'] == 'custom'
        ? raw['customText']?.toString().trim() ?? ''
        : '',
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
    'source': raw['source'] == 'custom' ? 'custom' : 'bank',
  });
}

ValidateTrainerParamsResult validateReadingEchoParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingEchoRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'customText': raw['source'] == 'custom'
        ? raw['customText']?.toString().trim() ?? ''
        : '',
    'echoHighlight': readingEchoSwitch(raw['echoHighlight']),
    'echoPauseMs': readingEchoPauseMs(raw['echoPauseMs']),
    'echoRepeat': readingEchoSwitch(raw['echoRepeat']),
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
    'source': raw['source'] == 'custom' ? 'custom' : 'bank',
  });
}

ValidateTrainerParamsResult validateReadingPhrasesParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingPhrasesRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
    'phraseMode': readingPhraseMode(raw['phraseMode']),
  });
}

ValidateTrainerParamsResult validateReadingFindSpanParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingFindSpanRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'findMode': readingFindMode(raw['findMode']),
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
  });
}

ValidateTrainerParamsResult validateReadingWordColumnsParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingWordColumnsRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'contentBank': raw['contentBank'],
  });
}

ValidateTrainerParamsResult validateReadingClozeParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingClozeRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'clozeMode': readingClozeMode(raw['clozeMode']),
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
  });
}

ValidateTrainerParamsResult validateReadingStoryOrderParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingStoryOrderRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
    'storyCards': readingStoryCards(raw['storyCards']),
  });
}

ValidateTrainerParamsResult validateReadingMainIdeaParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingMainIdeaRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
  });
}

ValidateTrainerParamsResult validateReadingAnagramParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingAnagramRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'anagramHint': readingAnagramHint(raw['anagramHint']),
    'anagramSlug': raw['anagramSlug']?.toString() ?? readingAnagramDefaultSlug,
  });
}

ValidateTrainerParamsResult validateReadingWordMazeParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingWordMazeRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'mazeMode': readingMazeMode(raw['mazeMode']),
    'passageId': raw['passageId']?.toString() ?? defaultPassageId,
  });
}

ValidateTrainerParamsResult validateReadingGridMaskParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingGridMaskRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    ..._passageSuccess(raw),
    'gridStep': readingGridStep(raw['gridStep']),
  });
}

ValidateTrainerParamsResult validateReadingSnakeParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingSnakeRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success(_passageSuccess(raw));
}

ValidateTrainerParamsResult validateReadingLinePaceParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingLinePaceRaw(raw);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    ..._passageSuccess(raw),
    'lineKeep': readingLineKeep(raw['lineKeep']),
    'linePaceMs': readingLinePaceMs(raw['linePaceMs']),
    'wordsPerLine': readingBlocksWordsPerLine(raw['wordsPerLine']),
  });
}

ValidateTrainerParamsResult validateReadingMarathonParams(
  Map<String, dynamic> raw,
) {
  final error = validateReadingWordListRaw(raw, allowMultiple: true);
  if (error != null) return _fail(error);
  return ValidateTrainerParamsResult.success({
    'contentBank': raw['contentBank'],
  });
}
