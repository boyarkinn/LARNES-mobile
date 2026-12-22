import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/features/admin/models/trainer_play.dart';
import 'package:larnes_mobile/trainers/catalog/registry.dart';
import 'package:larnes_mobile/trainers/mental_arithmetic/chain_generator/generate.dart';
import 'package:larnes_mobile/trainers/mental_arithmetic/chain_generator/types.dart';
import 'package:larnes_mobile/trainers/mental_arithmetic/topic_chain_table/parse_step.dart';
import 'package:larnes_mobile/trainers/mental_arithmetic/topic_chain_table/topic_chain_table_trainer.dart';
import 'package:larnes_mobile/trainers/runtime/validate_params.dart';

void main() {
  group('parseEditableStep', () {
    test('parses signed and bare amounts', () {
      expect(parseEditableStep('+12'), const ChainStep(amount: 12, sign: '+'));
      expect(parseEditableStep('-3'), const ChainStep(amount: 3, sign: '-'));
      expect(parseEditableStep('7'), const ChainStep(amount: 7, sign: '+'));
      expect(
        parseEditableStep(' + 40 '),
        const ChainStep(amount: 40, sign: '+'),
      );
    });

    test('rejects empty and invalid', () {
      expect(parseEditableStep(''), isNull);
      expect(parseEditableStep('+'), isNull);
      expect(parseEditableStep('0'), isNull);
      expect(parseEditableStep('1000'), isNull);
      expect(parseEditableStep('abc'), isNull);
    });
  });

  group('topic-chain-table params', () {
    test('defaults and rejects bad topic / counts', () {
      final ok = validateTrainerParams('topic-chain-table', {
        'topicId': 'simple-1',
        'actionCount': 4,
      });
      expect(ok.ok, isTrue);
      expect(ok.params?['exampleCount'], 5);

      final badTopic = validateTrainerParams('topic-chain-table', {
        'topicId': 'nope',
        'actionCount': 4,
      });
      expect(badTopic.ok, isFalse);

      final badCount = validateTrainerParams('topic-chain-table', {
        'topicId': 'simple-1',
        'actionCount': 4,
        'exampleCount': 13,
      });
      expect(badCount.ok, isFalse);
    });

    test('definition is non-interactive', () {
      final definition = getTrainerDefinition('topic-chain-table');
      expect(definition, isNotNull);
      expect(definition!.title, 'Таблица цепочек');
      expect(definition.isInteractive, isFalse);
    });

    test('maps chainTopicId form payload', () {
      final config = TrainerPlayConfig.fromJson({
        'status': 'success',
        'trainerKey': 'topic-chain-table',
        'title': 'Table',
        'direction': 'mental',
        'isInteractive': false,
        'defaultParams': {
          'chainTopicId': 'simple-1',
          'actionCount': 4,
          'exampleCount': 5,
        },
        'fields': [],
      });

      final payload = buildPlayParamsPayload(config, {
        'chainTopicId': 'friend-9-2digit',
        'actionCount': '6',
        'exampleCount': '5',
      });

      expect(payload['topicId'], 'friend-9-2digit');
      expect(payload['actionCount'], 6);
      expect(payload['exampleCount'], 5);
      expect(payload.containsKey('stepPauseSec'), isFalse);
      expect(payload.containsKey('chainTopicId'), isFalse);
    });
  });

  group('topic-chain-table generate', () {
    test('builds N independent chains', () {
      const topicId = 'simple-1';
      const actionCount = 4;
      const exampleCount = 5;
      final chains = List.generate(
        exampleCount,
        (_) => generateChain(
          GenerateConfig(
            topicId: topicId,
            actionCount: actionCount,
            signMode: 'mix',
          ),
        ),
      );

      expect(chains, hasLength(exampleCount));
      for (final chain in chains) {
        expect(chain.steps, hasLength(actionCount));
      }
    });
  });

  group('topic-chain-table widget', () {
    testWidgets('renders regenerate buttons and step cells', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1200,
              height: 800,
              child: TopicChainTableTrainer(
                params: {
                  'topicId': 'simple-1',
                  'actionCount': 4,
                  'exampleCount': 3,
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.refresh), findsNWidgets(3));
      expect(find.textContaining('+'), findsWidgets);
    });
  });

  testWidgets('example columns checks each answer and allows retrying zero', (tester) async {
    final definition = getTrainerDefinition('example-columns');
    expect(definition?.title, 'Столбики примеров');
    expect(definition?.isInteractive, isTrue);
    var completions = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TopicChainTableTrainer(
            checkAnswers: true,
            onComplete: () => completions += 1,
            params: const {
              'topicId': 'simple-1',
              'actionCount': 2,
              'exampleCount': 2,
              '__runtimeSnapshot': {
                'version': 1,
                'trainerKey': 'example-columns',
                'mode': 'materialized',
                'payload': {
                  'columns': [
                    [
                      {'amount': 5, 'sign': '+'},
                      {'amount': 5, 'sign': '-'},
                    ],
                    [
                      {'amount': 3, 'sign': '+'},
                      {'amount': 2, 'sign': '+'},
                    ],
                  ],
                },
              },
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final input = find.byType(TextField).first;
    final check = find.byType(FilledButton).first;
    expect(find.byIcon(Icons.refresh), findsNothing);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(tester.widget<FilledButton>(check).onPressed, isNull);

    await tester.enterText(input, '6');
    await tester.pump();
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
    expect(completions, 0);

    await tester.enterText(input, '0');
    await tester.pump();
    expect(find.byIcon(Icons.close), findsNothing);
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('-5'), findsOneWidget);
    expect(completions, 0);

    await tester.enterText(find.byType(TextField).last, '5');
    await tester.pump();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pump();
    expect(find.byIcon(Icons.check), findsNWidgets(2));
    await tester.pump(const Duration(milliseconds: 650));
    expect(completions, 1);
  });
}
