import 'dart:convert';
import 'package:larnes_mobile/trainers/mental_arithmetic/flash_cards/flash_cards_model.dart';
import 'package:larnes_mobile/trainers/mental_arithmetic/flashcard_digit_match/flashcard_digit_match_model.dart';
import 'package:larnes_mobile/trainers/shared/param_coerce.dart';

enum TrainerPlayFieldType {
  number,
  text,
  select,
  checkbox,
  multiSelect,
  contentBank,
}

class TrainerPlayFieldOption {
  const TrainerPlayFieldOption({
    required this.value,
    this.label,
    this.labelKey,
    this.groupLabelKey,
    this.variantLabelKey,
  });

  factory TrainerPlayFieldOption.fromJson(Map<String, dynamic> json) {
    return TrainerPlayFieldOption(
      value: json['value'] as String,
      label: json['label'] as String?,
      labelKey: json['labelKey'] as String?,
      groupLabelKey: json['groupLabelKey'] as String?,
      variantLabelKey: json['variantLabelKey'] as String?,
    );
  }

  final String value;
  final String? label;
  final String? labelKey;
  final String? groupLabelKey;
  final String? variantLabelKey;
}

class TrainerPlayFieldShowWhen {
  const TrainerPlayFieldShowWhen({required this.field, required this.equals});

  factory TrainerPlayFieldShowWhen.fromJson(Map<String, dynamic> json) {
    return TrainerPlayFieldShowWhen(
      field: json['field'] as String,
      equals: json['equals'] as String,
    );
  }

  final String field;
  final String equals;
}

class TrainerPlayField {
  const TrainerPlayField({
    required this.key,
    required this.labelKey,
    required this.type,
    this.min,
    this.max,
    this.maxLength,
    this.placeholder,
    this.options = const [],
    this.showWhen,
    this.allLabelKey,
    this.selectedLabels = false,
    this.optionToggleKey,
    this.optionToggleLabelKey,
    this.selectionMode = 'single',
  });

  factory TrainerPlayField.fromJson(Map<String, dynamic> json) {
    final optionsJson = json['options'] as List<dynamic>? ?? const [];
    final showWhenJson = json['showWhen'] as Map?;

    return TrainerPlayField(
      key: json['key'] as String,
      labelKey: json['labelKey'] as String,
      allLabelKey: json['allLabelKey'] as String?,
      selectedLabels: json['selectedLabels'] == true,
      optionToggleKey: json['optionToggleKey'] as String?,
      optionToggleLabelKey: json['optionToggleLabelKey'] as String?,
      selectionMode: json['selectionMode'] as String? ?? 'single',
      type: _parseType(json['type'] as String?),
      min: _parseOptionalNum(json['min']),
      max: _parseOptionalNum(json['max']),
      maxLength: json['maxLength'] as int?,
      placeholder: json['placeholder'] as String?,
      options: optionsJson
          .map(
            (item) => TrainerPlayFieldOption.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      showWhen: showWhenJson == null
          ? null
          : TrainerPlayFieldShowWhen.fromJson(
              Map<String, dynamic>.from(showWhenJson),
            ),
    );
  }

  final String key;
  final String labelKey;
  final String? allLabelKey;
  final bool selectedLabels;
  final String? optionToggleKey;
  final String? optionToggleLabelKey;
  final String selectionMode;
  final TrainerPlayFieldType type;
  final num? min;
  final num? max;
  final int? maxLength;
  final String? placeholder;
  final List<TrainerPlayFieldOption> options;
  final TrainerPlayFieldShowWhen? showWhen;

  bool isVisible(Map<String, String> values) {
    final condition = showWhen;
    if (condition == null) {
      return true;
    }
    return values[condition.field] == condition.equals;
  }
}

class TrainerPlayConfig {
  const TrainerPlayConfig({
    required this.trainerKey,
    required this.title,
    required this.direction,
    required this.isInteractive,
    required this.defaultParams,
    required this.fields,
  });

  factory TrainerPlayConfig.fromJson(Map<String, dynamic> json) {
    final fieldsJson = json['fields'] as List<dynamic>? ?? const [];
    final defaultsJson = json['defaultParams'] as Map? ?? const {};

    return TrainerPlayConfig(
      trainerKey: json['trainerKey'] as String,
      title: json['title'] as String,
      direction: json['direction'] as String? ?? 'mental',
      isInteractive: json['isInteractive'] as bool? ?? false,
      defaultParams: Map<String, dynamic>.from(defaultsJson),
      fields: fieldsJson
          .map(
            (item) => TrainerPlayField.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
    );
  }

  final String trainerKey;
  final String title;
  final String direction;
  final bool isInteractive;
  final Map<String, dynamic> defaultParams;
  final List<TrainerPlayField> fields;

  Map<String, String> initialValues() {
    return {
      for (final entry in defaultParams.entries)
        entry.key: _stringifyValue(entry.value),
    };
  }

  static String _stringifyValue(dynamic value) {
    if (value is Map) return jsonEncode(value);
    if (value is List) {
      return value.join(',');
    }
    return value?.toString() ?? '';
  }
}

class TrainerPlaySession {
  const TrainerPlaySession({required this.playUrl, required this.expiresAt});

  factory TrainerPlaySession.fromJson(Map<String, dynamic> json) {
    return TrainerPlaySession(
      playUrl: json['playUrl'] as String,
      expiresAt: json['expiresAt'] as String,
    );
  }

  final String playUrl;
  final String expiresAt;
}

class AdminTrainerPlayLaunch {
  const AdminTrainerPlayLaunch({
    required this.trainerKey,
    required this.title,
    required this.params,
  });

  final String trainerKey;
  final String title;
  final Map<String, dynamic> params;
}

TrainerPlayFieldType _parseType(String? raw) {
  switch (raw) {
    case 'content-bank':
      return TrainerPlayFieldType.contentBank;
    case 'multi-select':
      return TrainerPlayFieldType.multiSelect;
    case 'checkbox':
      return TrainerPlayFieldType.checkbox;
    case 'select':
      return TrainerPlayFieldType.select;
    case 'text':
      return TrainerPlayFieldType.text;
    case 'number':
    default:
      return TrainerPlayFieldType.number;
  }
}

num? _parseOptionalNum(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value;
  }
  return num.tryParse(value.toString());
}

Map<String, dynamic> buildPlayParamsPayload(
  TrainerPlayConfig config,
  Map<String, String> values,
) {
  if (config.trainerKey == 'letter-grid-match') {
    return {
      'practiceLetters': values['practiceLetters'],
      'gridSize': coerceInt(values['digit']) ?? 3,
      'filledCount': coerceInt(values['entityCount']) ?? 4,
      'letterCase': values['letterCase'],
    };
  }

  if (config.trainerKey == 'flashcard-digit-match') {
    return parseFlashcardMatchParamsFromInput(
      chainTopicId: values['chainTopicId'],
      pairCount: values['pairCount'],
      rounds: values['rounds'],
      targetMode: values['targetMode'],
      topicId: values['topicId'],
      totalRods: values['totalRods'],
    );
  }

  if (config.trainerKey == 'flash-cards') {
    return parseFlashCardParamsFromInput(
      cardCount: values['cardCount'] ?? values['rounds'],
      chainTopicId: values['chainTopicId'],
      topicId: values['topicId'],
      totalRods: values['totalRods'],
      values: values['values'],
      value: values['value'],
    );
  }

  if (config.trainerKey == 'topic-chain-flash') {
    return {
      'actionCount': coerceInt(values['actionCount']) ?? 5,
      'exampleCount': coerceInt(values['exampleCount']) ?? 1,
      'solveMode': values['solveMode'] == 'mental' ? 'mental' : 'abacus',
      'stepPauseSec': coerceDouble(values['stepPauseSec']) ?? 1,
      'reviewErrors': values['reviewErrors'] == 'true',
      'errorReviewStepSec': coerceDouble(values['errorReviewStepSec']) ?? 3,
      'topicId': values['chainTopicId'] ?? values['topicId'] ?? 'simple-1',
    };
  }

  if (config.trainerKey == 'topic-chain-table' ||
      config.trainerKey == 'example-columns') {
    return {
      'actionCount': coerceInt(values['actionCount']) ?? 4,
      'exampleCount': coerceInt(values['exampleCount']) ?? 5,
      'topicId': values['chainTopicId'] ?? values['topicId'] ?? 'simple-1',
    };
  }

  if (config.trainerKey == 'fly-track') {
    return {
      'gridSize':
          coerceInt(values['digit']) ?? coerceInt(values['gridSize']) ?? 4,
      'rounds': coerceInt(values['rounds']) ?? 1,
      'stepCount': coerceInt(values['stepCount']) ?? 5,
      'stepPauseSec': coerceDouble(values['stepPauseSec']) ?? 1.5,
    };
  }

  final payload = <String, dynamic>{
    if (config.trainerKey == 'abacus-warmup' &&
        values['withExplanations'] != null)
      'withExplanations': values['withExplanations'] == 'true',
  };
  for (final field in config.fields) {
    if (!field.isVisible(values)) {
      continue;
    }
    final raw = values[field.key];
    if (field.type == TrainerPlayFieldType.contentBank) {
      try {
        final decoded = jsonDecode(raw ?? '{}');
        if (decoded is Map)
          payload[field.key] = Map<String, dynamic>.from(decoded);
      } catch (_) {
        /* Server validates selection. */
      }
      continue;
    }
    if (field.type == TrainerPlayFieldType.multiSelect) {
      final selected = raw == 'all'
          ? field.options.map((option) => option.value)
          : (raw ?? '').split(',').where((value) => value.isNotEmpty);
      payload[field.key] = selected
          .map((value) => num.tryParse(value) ?? value)
          .toList();
      final companion = field.optionToggleKey == null
          ? null
          : values[field.optionToggleKey];
      if (field.optionToggleKey != null &&
          companion != null &&
          companion != 'inherit') {
        payload[field.optionToggleKey!] = companion
            .split(',')
            .where((id) => id.isNotEmpty)
            .toList();
      }
      continue;
    }
    if (raw == null || raw.isEmpty) {
      continue;
    }
    if (field.type == TrainerPlayFieldType.number) {
      payload[field.key] = num.tryParse(raw) ?? raw;
    } else if (field.type == TrainerPlayFieldType.checkbox) {
      payload[field.key] = raw == 'true';
    } else {
      payload[field.key] = raw;
    }
  }
  return payload;
}
