/// Все зарегистрированные trainerKey (паритет с web registry).
enum TrainerKey {
  abacusTopicExplanation('abacus-topic-explanation'),
  abacusWarmup('abacus-warmup'),
  flashCards('flash-cards'),
  appleCountShow('apple-count-show'),
  digitFindTap('digit-find-tap'),
  digitTrace('digit-trace'),
  dotsDigitAbacus('dots-digit-abacus'),
  exampleVisualization('example-visualization'),
  flashcardDigitMatch('flashcard-digit-match'),
  fruitCountTap('fruit-count-tap'),
  letterBuild('letter-build'),
  letterCaseColor('letter-case-color'),
  letterPairConnect('letter-pair-connect'),
  wordCubes('word-cubes'),
  syllablePairConnect('syllable-pair-connect'),
  letterCaseMatch('letter-case-match'),
  letterColor('letter-color'),
  letterComplete('letter-complete'),
  letterConnectDots('letter-connect-dots'),
  letterDrawShow('letter-draw-show'),
  letterFindBySound('letter-find-by-sound'),
  letterFindTap('letter-find-tap'),
  letterFirstBySound('letter-first-by-sound'),
  letterGridMatch('letter-grid-match'),
  letterHalfDraw('letter-half-draw'),
  letterMarqueeTap('letter-marquee-tap'),
  letterNameAloud('letter-name-aloud'),
  stroopColors('stroop-colors'),
  schulteTable('schulte-table'),
  wedgeTables('wedge-tables'),
  readingShutter('reading-shutter'),
  readingVanish('reading-vanish'),
  readingTug('reading-tug'),
  readingUpsideDown('reading-upside-down'),
  readingPaceTrack('reading-pace-track'),
  readingNoisyText('reading-noisy-text'),
  readingPointer('reading-pointer'),
  readingBlocks('reading-blocks'),
  readingTree('reading-tree'),
  readingFlash('reading-flash'),
  readingFixation('reading-fixation'),
  readingDiagonal('reading-diagonal'),
  readingReread('reading-reread'),
  readingEcho('reading-echo'),
  readingPhrases('reading-phrases'),
  readingFindSpan('reading-find-span'),
  readingWordColumns('reading-word-columns'),
  readingMarathon('reading-marathon'),
  readingCloze('reading-cloze'),
  readingStoryOrder('reading-story-order'),
  readingMainIdea('reading-main-idea'),
  readingAnagram('reading-anagram'),
  readingWordMaze('reading-word-maze'),
  readingGridMask('reading-grid-mask'),
  readingSnake('reading-snake'),
  readingLinePace('reading-line-pace'),
  letterOddOneOut('letter-odd-one-out'),
  letterOrientationPick('letter-orientation-pick'),
  letterPlaceInWord('letter-place-in-word'),
  letterTrace('letter-trace'),
  letterWordLink('letter-word-link'),
  numberComposition('number-composition'),
  numberRowShow('number-row-show'),
  shopPay('shop-pay'),
  staticExampleShow('static-example-show'),
  topicChainFlash('topic-chain-flash'),
  topicChainTable('topic-chain-table'),
  exampleColumns('example-columns'),
  flyTrack('fly-track');

  const TrainerKey(this.apiValue);

  final String apiValue;

  static TrainerKey? tryParse(String? value) {
    if (value == null || value.isEmpty) {
      return null;
    }
    for (final key in TrainerKey.values) {
      if (key.apiValue == value) {
        return key;
      }
    }
    return null;
  }

  static bool isRegistered(String value) => tryParse(value) != null;
}
