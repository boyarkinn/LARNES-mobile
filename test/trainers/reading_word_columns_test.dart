import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/trainers/reading/reading_word_columns/model.dart';
import 'package:larnes_mobile/trainers/shared/shuffled_cycle.dart';
import 'package:larnes_mobile/trainers/reading/reading_word_columns/reading_word_columns_trainer.dart';

void main() {
  test('an earlier checkpoint resumes by count in the list order', () {
    final saved = ShuffledCycle.restore({
      'order': [2, 0, 1],
      'position': 1,
      'randomState': 4264,
      'consumed': 4,
    }, 3)!;
    final resumed = wordColumnsSequence([0, 1, 2], consumed: saved.consumed);
    expect(resumed.order, [0, 1, 2]);
    expect(resumed.position, 1);
    expect(resumed.consumed, 4);
  });
  testWidgets(
    'arrows navigate in list order and Stop saves the confirmed word count',
    (tester) async {
      var completed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReadingWordColumnsTrainer(
              params: const {
                '__runtimeSnapshot': {
                  'version': 1,
                  'trainerKey': 'reading-word-columns',
                  'mode': 'materialized',
                  'payload': {
                    'words': ['и́ва', 'ёж', 'а́ист'],
                  },
                },
              },
              onComplete: () => completed++,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 13));
      expect(find.text('Start'), findsNothing);
      expect(find.text('3'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      final back = find.byTooltip('Back');
      final forward = find.byTooltip('Forward');
      final backButton = find.descendant(
        of: back,
        matching: find.byType(FilledButton),
      );
      expect(tester.widget<FilledButton>(backButton).onPressed, isNull);
      for (final word in ['и́ва', 'ёж', 'а́ист', 'и́ва']) {
        expect(find.text(word), findsOneWidget);
        await tester.tap(forward);
        await tester.pump();
      }
      expect(find.text('ёж'), findsOneWidget);
      await tester.tap(back);
      await tester.pump();
      expect(find.text('и́ва'), findsOneWidget);
      await tester.tap(forward);
      await tester.pump();
      expect(find.text('ёж'), findsOneWidget);
      await tester.tap(back);
      await tester.pump();
      expect(find.text('и́ва'), findsOneWidget);
      await tester.tap(find.text('STOP'));
      await tester.pump();
      expect(find.text('4'), findsOneWidget);
      expect(completed, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
