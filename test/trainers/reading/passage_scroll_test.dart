import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/trainers/reading/shared/passage.dart';
import 'package:larnes_mobile/trainers/reading/shared/text_passage_display.dart';

void main() {
  for (final narration in [false, true]) {
    final mode = narration ? 'narrated' : 'timed';
    testWidgets('$mode passage follows wrapped lines and yields to a drag', (
      tester,
    ) async {
      final rows = List.generate(30, (index) => 'Строка $index.');
      final units = buildVanishUnits(rows.join('\n'));
      final row = ValueNotifier<int>(0);
      addTearDown(row.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 360,
              height: 360,
              child: ValueListenableBuilder<int>(
                valueListenable: row,
                builder: (context, index, _) {
                  final prefix = rows.take(index).join('\n');
                  final offset = index == 0 ? 0 : prefix.length + 1;
                  final order = vanishLetterCount(buildVanishUnits(prefix));
                  return TextPassageDisplay(
                    units: units,
                    followReading: true,
                    centered: !narration,
                    hiddenOrder: narration ? 0 : order,
                    focusTextOffset: narration ? offset : null,
                    hiddenTextOffset: narration ? offset : null,
                  );
                },
              ),
            ),
          ),
        ),
      );
      final viewport = find.byType(SingleChildScrollView);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      expect(position.pixels, 0);
      expect(position.maxScrollExtent, greaterThan(360));

      row.value = 1;
      await tester.pumpAndSettle();
      expect(position.pixels, 0);

      row.value = 9;
      await tester.pump();
      expect(position.pixels, 0);
      await tester.pump(); // First ticker frame sets the animation origin.
      await tester.pump(const Duration(milliseconds: 80));
      final moving = position.pixels;
      expect(moving, greaterThan(0));
      await tester.pumpAndSettle();
      final followed = position.pixels;
      expect(followed, greaterThan(moving));

      await tester.drag(viewport, const Offset(0, -250));
      await tester.pumpAndSettle();
      final manual = position.pixels;
      expect(manual, greaterThan(followed + 120));
      row.value = 10;
      await tester.pumpAndSettle();
      expect(position.pixels, manual);
    });
  }
}
