import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:larnes_mobile/app/theme/parent_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:larnes_mobile/trainers/reading/shared/reading_word_display.dart';
import 'package:larnes_mobile/trainers/shared/trainer_ready_countdown.dart';
import 'package:larnes_mobile/trainers/runtime/runtime_snapshot.dart';
import 'package:larnes_mobile/trainers/runtime/trainer_result_scope.dart';
import 'package:larnes_mobile/trainers/shared/shuffled_cycle.dart';
import 'package:larnes_mobile/trainers/shared/instruction/trainer_instruction_scene.dart';
import 'package:larnes_mobile/trainers/reading/shared/reading_instruction.dart';
import 'model.dart';

class ReadingWordColumnsTrainer extends StatefulWidget {
  const ReadingWordColumnsTrainer({
    super.key,
    required this.params,
    this.onComplete,
  });
  final Map<String, dynamic> params;
  final VoidCallback? onComplete;
  @override
  State<ReadingWordColumnsTrainer> createState() => _ReadingWordColumnsState();
}

class _ReadingWordColumnsState extends State<ReadingWordColumnsTrainer> {
  List<String> _words = [];
  ShuffledCycle? _sequence;
  int _wordIndex = 0;
  String _phase = 'instruction', _instruction = '';
  int _length = 0;
  bool _loaded = false, _loading = false, _saving = false, _failed = false;
  TrainerResultScope? _scope;
  void Function()? _cancel;
  Future<void> _writes = Future.value();
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded || _loading) return;
    _scope = TrainerResultScope.maybeOf(context);
    _loading = true;
    final payload = readTrainerRuntimeSnapshot(
      'reading-word-columns',
      widget.params,
    );
    _words = (payload?['words'] as List? ?? []).whereType<String>().toList();
    if (_words.isNotEmpty) {
      _sequence = wordColumnsSequence(
        List<int>.generate(_words.length, (index) => index),
      );
    }
    unawaited(_restore());
  }

  Future<void> _restore() async {
    try {
      final key = _scope?.storageKey;
      final saved = key == null
          ? null
          : (await SharedPreferences.getInstance()).getString(key);
      if (saved != null && mounted) {
        final raw = jsonDecode(saved);
        final sequence = ShuffledCycle.restore(raw['sequence'], _words.length);
        if (sequence != null &&
            _sequence != null &&
            [
              'instruction',
              'ready',
              'reading',
              'finished',
            ].contains(raw['phase'])) {
          final savedIndex = raw['wordIndex'];
          _wordIndex = savedIndex is int &&
                  savedIndex >= 0 &&
                  savedIndex <= sequence.consumed
              ? savedIndex
              : sequence.consumed;
          _sequence = wordColumnsSequence(
            _sequence!.order,
            consumed: sequence.consumed,
            wordIndex: _wordIndex,
          );
          _phase = raw['phase'];
          _failed = _phase == 'finished';
        }
      }
    } catch (_) {
      /* Optional resume cache. */
    }
    if (!mounted) return;
    setState(() => _loaded = true);
    if (_phase == 'instruction') _startInstruction();
  }

  void _persist() {
    final key = _scope?.storageKey;
    if (key == null || _sequence == null) return;
    final value = jsonEncode({
      'phase': _phase,
      'sequence': _sequence!.toJson(),
      'wordIndex': _wordIndex,
    });
    _writes = _writes.catchError((Object _) {}).then((_) async {
      await (await SharedPreferences.getInstance()).setString(key, value);
    });
  }

  void _startInstruction() {
    final language = Localizations.localeOf(context).languageCode;
    _cancel = startReadingInstruction(
      trainerKey: 'reading-word-columns',
      fallbackText:
          wordColumnsInstructions[language] ?? wordColumnsInstructions['ru']!,
      fallbackMs: wordColumnsInstructionMs,
      preferProvidedText: true,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
      isMounted: () => mounted,
      onFrame: (text, length) {
        if (mounted) {
          setState(() {
            _instruction = text;
            _length = length;
          });
        }
      },
      onFinished: () {
        if (mounted) {
          setState(() => _phase = 'ready');
          _persist();
        }
      },
    );
  }

  void _move(int step) {
    final current = _sequence;
    if (_phase != 'reading' || current == null) return;
    final next = moveWordColumns(
      current.order,
      consumed: current.consumed,
      wordIndex: _wordIndex,
      step: step,
    );
    setState(() {
      _wordIndex = next.wordIndex;
      _sequence = next.sequence;
    });
    _persist();
  }

  Future<void> _finish() async {
    if (_saving || _sequence == null) return;
    setState(() {
      _saving = true;
      _failed = false;
      _phase = 'finished';
    });
    _persist();
    try {
      await _writes.catchError((Object _) {});
      if (!mounted) return;
      await _scope?.save(context, {
        'kind': 'word-count',
        'wordsRead': _sequence!.consumed,
      });
      if (mounted) widget.onComplete?.call();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _cancel?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    String label(String ru, String en, String ar) => lang == 'ar'
        ? ar
        : lang == 'en'
        ? en
        : ru;
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    if (_sequence == null) {
      return Center(
        child: Text(
          label(
            'В выбранной подтеме нет русских слов.',
            'There are no Russian words in this subtopic.',
            'لا توجد كلمات روسية في هذا الموضوع الفرعي.',
          ),
        ),
      );
    }
    if (_phase == 'instruction') {
      return TrainerInstructionScene(length: _length, text: _instruction);
    }
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    final retryStyle = FilledButton.styleFrom(
      backgroundColor: ParentColors.shell,
      foregroundColor: Colors.white,
      elevation: 0,
      minimumSize: const Size(0, 48),
      shape: buttonShape,
    );
    Widget arrow(
      String text,
      IconData icon,
      Color color,
      VoidCallback? onPressed,
    ) => Tooltip(
      message: text,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFF4D5DA),
          disabledForegroundColor: const Color(0xFFA23241),
          elevation: 0,
          minimumSize: const Size(0, 56),
          shape: buttonShape,
        ),
        child: Icon(icon, size: 36),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) => Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_phase == 'ready')
                TrainerReadyCountdown(
                  onComplete: () {
                    if (_phase != 'ready') return;
                    setState(() => _phase = 'reading');
                    _persist();
                  },
                )
              else if (_phase == 'finished') ...[
                Text(
                  '${_sequence!.consumed}',
                  style: const TextStyle(fontSize: 48),
                ),
                if (_saving) const CircularProgressIndicator(),
                if (_failed) ...[
                  Text(
                    label(
                      'Не удалось сохранить результат.',
                      'Could not save the result.',
                      'تعذّر حفظ النتيجة.',
                    ),
                  ),
                  FilledButton(
                    onPressed: () => unawaited(_finish()),
                    style: retryStyle,
                    child: Text(
                      label(
                        'Повторить сохранение',
                        'Retry saving',
                        'أعد محاولة الحفظ',
                      ),
                    ),
                  ),
                ],
              ] else ...[
                ReadingWordDisplay(word: _words[_sequence!.position]),
                const SizedBox(height: 24),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: arrow(
                                label('Назад', 'Back', 'رجوع'),
                                Icons.arrow_back_rounded,
                                const Color(0xFFB93645),
                                _wordIndex == 0 ? null : () => _move(-1),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: arrow(
                                label('Вперёд', 'Forward', 'إلى الأمام'),
                                Icons.arrow_forward_rounded,
                                const Color(0xFF21764E),
                                () => _move(1),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => unawaited(_finish()),
                          iconAlignment: IconAlignment.end,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFE5E5E5),
                            foregroundColor: const Color(0xFF262626),
                            elevation: 0,
                            minimumSize: const Size(0, 56),
                            textStyle: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                            side: const BorderSide(color: Color(0xFFD4D4D4)),
                            shape: buttonShape,
                          ),
                          icon: const Icon(Icons.close_rounded, size: 28),
                          label: Text(label('СТОП', 'STOP', 'توقف')),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
