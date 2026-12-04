import 'dart:io';

import 'package:asstra/1.library.train.and.play/texts/text.execution.dart';
import 'package:asstra/1.library.train.and.play/texts/text.startdialog.dart';
import 'package:asstra/1.library.train.and.play/do.execution.dart';
import 'package:asstra/1.library.train.and.play/view.3execution.dart';
import 'package:asstra/1.library.train.and.play/view.4results.dart';
import 'package:asstra/1.library.train.and.play/do.train_and_play.dart';
import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/app.runtime.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

late Directory hiveDir;

// the identity of the knowledge field of the tests, other than its name 'Key - Value'
const keyValueId = 'fKeyValue';

void main() {
  // a game of any kind: the kind of the configuration follows the mode
  PlayingConfig gameConfig(DirectionMode direction, PlayingMode mode, int duration) => switch (mode) {
    PlayingMode.match => MatchConfig(direction, duration),
    PlayingMode.race => RaceConfig(direction, duration),
    PlayingMode.endlessQuiz => EndlessQuizConfig(direction),
  };

  setUpAll(() {
    // wrong answers are persisted as recent errors
    hiveDir = Directory.systemTemp.createTempSync('asstra_execution_test');
    Hive.init(hiveDir.path);
  });

  tearDownAll(() {
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  /// a session on the runtime data of the test; the tests prepare and check the state through it
  ExecutionSession newSession({required List<KnowledgeField> knowledgeFields, required ExecConfig execConfig, bool recentErrorsMode = false}) =>
      ExecutionSession(appRuntimeData, knowledgeFields: knowledgeFields, execConfig: execConfig, recentErrorsMode: recentErrorsMode);

  KnowledgeField fieldWithAnswers(List<String> answers, String template, {String type = 'oneWay'}) {
    var field = KnowledgeField('Area', 'Key', 'Value', type, template, template, id: keyValueId);
    for (var i = 0; i < answers.length; i++) {
      field.addKeyValuePair('key $i', answers[i]);
    }
    return field;
  }

  /// recent errors of the given keys in one direction
  List<RecentErrorId> errorsOf(List<String> keys, {bool reversed = false}) => [for (var key in keys) (key: key, reversed: reversed)];

  /// [beforeFirstQuest] may prepare the execution state, the first quest is drawn afterwards
  Future<ExecutionSession> pumpExecution(WidgetTester tester, List<String> answers, {double textScale = 1.0, double width = 400, String template = 'What is <X>?', bool learning = false, int numberOfAnswersInQuest = 4,
                                            DirectionMode direction = DirectionMode.forwards, PlayingMode? game, void Function(ExecutionSession view)? beforeFirstQuest}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var field = fieldWithAnswers(answers, template,
        type: direction == DirectionMode.forwards ? KnowledgeFieldType.oneWay.name : KnowledgeFieldType.twoWay.name);
    appRuntimeData = AssTraRuntimeData(false,
        AssTraConfig.fromString("numberOfAnswersInQuest=$numberOfAnswersInQuest"),
        AppLastValueSetting.fromString(""),
        [field],
        {},
        EndlessQuizProperties.fromString(""),
        AssociationsLearned());
    var view = newSession(
        knowledgeFields: [field],
        execConfig: game != null ? gameConfig(direction, game, 60)
                    : learning ? LearningConfig(direction, TrainingMode.muchKnowledge)
                    : TrainingConfig(direction, TrainingMode.muchKnowledge));
    beforeFirstQuest?.call(view);
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(textScale)), child: AssTraExecutionView(session: view))));
    await tester.pump();
    return view;
  }

  final longAnswers = List.generate(4, (i) =>
      'This is a very long answer number $i that goes on and on and on, '
      'so that it cannot be shown in three lines of the answer button at all, not even close');

  /// All truncated answer texts must really show their suffix, i.e. the rendered paragraph must not exceed the line limit.
  void expectTruncatedTextsFullyVisible(WidgetTester tester, {double textScale = 1.0}) {
    final finder = find.textContaining(kTruncSuffix, findRichText: true);
    expect(finder, findsWidgets);
    for (final element in finder.evaluate()) {
      final paragraph = element.renderObject as RenderParagraph;
      expect(paragraph.didExceedMaxLines, isFalse, reason: 'suffix is cut off');
      expect(paragraph.size.height, lessThanOrEqualTo(kMaxAnswerLines * kAnswerFontSize * textScale * 1.6));
    }
  }

  /// Every answer text lies completely inside its bordered button: no line is cut at the top or bottom by the border.
  /// The inset is the padding (5) plus the widest border (8) of the answer buttons.
  void expectAnswerTextsInsideTheirBoxes(WidgetTester tester) {
    final boxes = find.byWidgetPredicate((widget) => widget is Container && widget.decoration is BoxDecoration
        && (widget.decoration as BoxDecoration).border != null);
    expect(boxes, findsWidgets);
    const inset = 5 + 8;
    for (final box in boxes.evaluate()) {
      final boxRect = tester.getRect(find.byWidget(box.widget));
      final texts = find.descendant(of: find.byWidget(box.widget), matching: find.byType(RichText));
      for (final element in texts.evaluate()) {
        final textRect = tester.getRect(find.byWidget(element.widget));
        expect(textRect.top, greaterThanOrEqualTo(boxRect.top + inset - 0.5), reason: 'top line cut by the border');
        expect(textRect.bottom, lessThanOrEqualTo(boxRect.bottom - inset + 0.5), reason: 'bottom line cut by the border');
      }
    }
  }

  for (var scale in [1.0, 1.3, 2.0]) {
    for (var width in [320.0, 400.0]) {
      testWidgets('long answers: no overflow, suffix visible (scale $scale, width $width)', (tester) async {
        await pumpExecution(tester, longAnswers, textScale: scale, width: width);
        expect(tester.takeException(), isNull);
        expectTruncatedTextsFullyVisible(tester, textScale: scale);
        expectAnswerTextsInsideTheirBoxes(tester);
      });
    }
  }

  // the button is high enough for the scaled text: the third line is shown, not only two lines with a cut
  for (var scale in [1.15, 1.3, 2.0]) {
    testWidgets('long answers use all three lines at font scale $scale', (tester) async {
      await pumpExecution(tester, longAnswers, textScale: scale, width: 360);
      expect(tester.takeException(), isNull);
      final paragraphs = find.textContaining(kTruncSuffix, findRichText: true).evaluate().map((e) => e.renderObject as RenderParagraph);
      expect(paragraphs, isNotEmpty);
      final twoLinesHeight = 2 * kAnswerFontSize * scale * kAnswerLineHeight;
      for (final paragraph in paragraphs) {
        expect(paragraph.size.height, greaterThan(twoLinesHeight + 1), reason: 'only two lines shown: ${paragraph.text.toPlainText()}');
      }
      expectTruncatedTextsFullyVisible(tester, textScale: scale);
      expectAnswerTextsInsideTheirBoxes(tester);
    });
  }

  testWidgets('answer texts stay inside their box after an answer is rated (the border gets wider)', (tester) async {
    await pumpExecution(tester, longAnswers, textScale: 2.0, width: 320);
    await tester.tap(find.byType(InkWell).first); // answered: the border of the rated buttons is 8 wide
    await tester.pump();
    expect(tester.takeException(), isNull);
    expectAnswerTextsInsideTheirBoxes(tester);
    await tester.pump(const Duration(seconds: 10)); // the next quest is shown
  });

  testWidgets('answers show *italic* and **bold** without the stars', (tester) async {
    await pumpExecution(tester, ['*laufen*', '**rennen**', 'walk', 'run']);
    expect(find.textContaining('*', findRichText: true), findsNothing);
    expect(find.textContaining('laufen', findRichText: true), findsOneWidget);
    expect(find.textContaining('rennen', findRichText: true), findsOneWidget);
    Iterable<TextSpan> spansOf(InlineSpan span) sync* {
      if (span is TextSpan) {
        yield span;
        for (var child in span.children ?? const <InlineSpan>[]) { yield* spansOf(child); }
      }
    }
    final spans = tester.widgetList<RichText>(find.byType(RichText)).map((rich) => rich.text).expand(spansOf).toList();
    final italic = spans.singleWhere((span) => span.text == 'laufen');
    expect(italic.style?.fontStyle, FontStyle.italic);
    final bold = spans.singleWhere((span) => span.text == 'rennen');
    expect(bold.style?.fontWeight, FontWeight.bold);
    expect(spans.where((span) => span.style?.fontStyle == FontStyle.italic).map((span) => span.text), ['laufen']);
  });

  for (var game in <PlayingMode?>[null, PlayingMode.match]) {
    testWidgets('the progress in the footer keeps its font size when there is room for it (${game?.name ?? 'training'})', (tester) async {
      // the test font is wider than the real one: 800 is enough room for the progress at full size
      await pumpExecution(tester, List.generate(4, (i) => 'answer $i'), width: 800, game: game);
      final progress = find.byWidgetPredicate((widget) => widget is Text && widget.data != null
          && (widget.data!.contains(' | ') || widget.data!.contains(' / ')));
      expect(progress, findsOneWidget);
      // a FittedBox shrinks the text: its shown width is then smaller than its layout width
      expect(tester.getRect(progress).width / tester.getSize(progress).width, closeTo(1, 0.01));
    });
  }

  testWidgets('one very long word without spaces', (tester) async {
    await pumpExecution(tester, List.generate(4, (i) => '${'x' * 300}$i')); // answers must differ, or the quest generator never ends
    expect(tester.takeException(), isNull);
    expectTruncatedTextsFullyVisible(tester);
  });

  /// the vertical gaps between the answer buttons (the ones with the purple/green/red border)
  List<double> answerButtonGaps(WidgetTester tester) {
    final buttons = find.byType(InkWell).evaluate().toList();
    final rects = buttons.map((e) => tester.getRect(find.byWidget(e.widget))).where((rect) => rect.width > 200).toList();
    return [for (var i = 1; i < rects.length; i++) rects[i].top - rects[i - 1].bottom];
  }

  testWidgets('answer buttons are distributed evenly over free space', (tester) async {
    await pumpExecution(tester, List.generate(4, (i) => 'answer $i'), numberOfAnswersInQuest: 4);
    var fewGaps = answerButtonGaps(tester);
    expect(fewGaps, hasLength(3));
    // fewer buttons than fit: the gaps are larger than the regular one (height / kAnswerButtonGapDivisor + 5) and equal
    for (var gap in fewGaps) {
      expect(gap, greaterThan(800 / kAnswerButtonGapDivisor + 5 + 1));
      expect(gap, closeTo(fewGaps.first, 1.5));
    }

    await pumpExecution(tester, List.generate(12, (i) => 'answer $i'), numberOfAnswersInQuest: 9);
    var manyGaps = answerButtonGaps(tester);
    expect(manyGaps, hasLength(8));
    // more buttons than fit: the regular gap, the area scrolls
    for (var gap in manyGaps) {
      expect(gap, closeTo(800 / kAnswerButtonGapDivisor + 5, 0.01));
    }
  });

  testWidgets('configured number of answers is used', (tester) async {
    var view = await pumpExecution(tester, List.generate(12, (i) => 'answer $i'), numberOfAnswersInQuest: 9);
    expect(tester.takeException(), isNull);
    expect(view.questData.possibleAnswers, hasLength(9));
    expect(view.questData.possibleAnswers.toSet(), hasLength(9));
  });

  testWidgets('field with fewer distinct values than configured answers shows fewer answers and does not hang', (tester) async {
    // one-way field: 6 associations, but only 3 distinct values
    var view = await pumpExecution(tester, ['A', 'A', 'B', 'B', 'C', 'C'], numberOfAnswersInQuest: 9);
    expect(tester.takeException(), isNull);
    expect(view.questData.possibleAnswers, hasLength(3));
    expect(view.questData.possibleAnswers.toSet(), {'A', 'B', 'C'});
  });

  testWidgets('the first wrong answer is the one most similar to the correct answer', (tester) async {
    const mostSimilar = {'Rome': 'Roma', 'Roma': 'Rome', 'Berlin': 'Bern', 'Bern': 'Berlin'};
    for (var i = 0; i < 20; i++) { // the drawn association is random
      var view = await pumpExecution(tester, mostSimilar.keys.toList(), numberOfAnswersInQuest: 2);
      var quest = view.questData;
      expect(quest.possibleAnswers.toSet(), {quest.correctAnswer, mostSimilar[quest.correctAnswer]});
    }
  });

  final longTemplate ='${List.generate(40, (i) => 'word$i').join(' ')} <X>?';

  testWidgets('long question is cut after five lines, footer stays visible, tap shows all text with one Back button', (tester) async {
    await pumpExecution(tester, longAnswers, template: longTemplate);
    expect(tester.takeException(), isNull);
    final marked = find.textContaining(kTruncSuffix, findRichText: true).evaluate()
        .where((e) => (e.renderObject as RenderParagraph).text.toPlainText().contains('word0')).toList();
    expect(marked, hasLength(1));
    expect((marked.single.renderObject as RenderParagraph).didExceedMaxLines, isFalse);
    expect(find.byIcon(infoIcon), findsOneWidget); // footer row is visible

    await tester.tap(find.textContaining('word0', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('word39', findRichText: true), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Back'), findsOneWidget);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.byType(ElevatedButton)), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Back'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('short question is not cut and tapping it does nothing', (tester) async {
    await pumpExecution(tester, longAnswers);
    final question = find.textContaining('What is', findRichText: true);
    expect(question, findsOneWidget);
    await tester.tap(question);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  group('learning mode', () {
    final shortAnswers = List.generate(4, (i) => 'answer $i');
    final skipButton = find.widgetWithText(ElevatedButton, textExecutionSkipButton);
    final tellButton = find.widgetWithText(ElevatedButton, textExecutionTellButton);
    final correctButton = find.widgetWithText(ElevatedButton, textExecutionCorrectButton);
    final wrongButton = find.widgetWithText(ElevatedButton, textExecutionWrongButton);


    testWidgets('has no answer buttons, only Skip and Tell', (tester) async {
      await pumpExecution(tester, shortAnswers, learning: true);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('answer ', findRichText: true), findsNothing);
      expect(skipButton, findsOneWidget);
      expect(tellButton, findsOneWidget);
      expect(correctButton, findsNothing);
      expect(wrongButton, findsNothing);
      expect(find.widgetWithText(ElevatedButton, textExecutionBreak), findsOneWidget);
      // Skip and Tell sit in the vertical middle of the screen (height 800)
      expect(tester.getCenter(skipButton).dy, inInclusiveRange(350, 450));
      expect(tester.getCenter(tellButton).dy, inInclusiveRange(350, 450));
    });

    testWidgets('Tell hides Skip and Tell, shows the answer, Correct and Wrong', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true, width: 600);
      await tester.tap(tellButton);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(skipButton, findsNothing);
      expect(tellButton, findsNothing);
      expect(find.textContaining(view.questData.correctAnswer, findRichText: true), findsOneWidget);
      expect(correctButton, findsOneWidget);
      expect(wrongButton, findsOneWidget);
      // Correct and Wrong sit in the vertical middle like Skip and Tell (height 800)
      expect(tester.getCenter(correctButton).dy, inInclusiveRange(350, 450));
      expect(tester.getCenter(wrongButton).dy, inInclusiveRange(350, 450));
      // the answer is centered between the question and the buttons
      final questionBottom = tester.getBottomLeft(find.textContaining('What is', findRichText: true)).dy;
      final buttonsTop = tester.getTopLeft(correctButton).dy;
      final answerCenter = tester.getCenter(find.textContaining(view.questData.correctAnswer, findRichText: true)).dy;
      expect(answerCenter, closeTo((questionBottom + buttonsTop) / 2, 15));
    });

    testWidgets('Correct counts as correct answer and shows the next question at once', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true);
      await tester.tap(tellButton);
      await tester.pump();
      await tester.tap(correctButton);
      await tester.pump();
      expect(view.questOkCounter, 1);
      expect(view.wrongAnswered, isEmpty);
      expect(view.questData.actualAnswer, isNull); // a new quest is shown
      expect(view.answerRevealed, isFalse);
      expect(skipButton, findsOneWidget);
      expect(tellButton, findsOneWidget);
      expect(correctButton, findsNothing);
    });

    testWidgets('Wrong counts as wrong answer and shows the next question at once', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true);
      await tester.tap(tellButton);
      await tester.pump();
      await tester.tap(wrongButton);
      await tester.pump();
      expect(view.questOkCounter, 0);
      expect(view.wrongAnswered, isNotEmpty);
      expect(view.questData.actualAnswer, isNull); // a new quest is shown
      expect(skipButton, findsOneWidget);
      expect(tellButton, findsOneWidget);
    });

    testWidgets('Skip counts as correct, is learned for this session and shows the next question at once', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true);
      var firstKey = view.questData.questKey;
      await tester.tap(skipButton);
      await tester.pump();
      expect(view.questOkCounter, 1);
      expect(view.learnedAssociationKeysThisSession, contains(firstKey));
      expect(view.questData.actualAnswer, isNull); // a new quest is shown
      expect(skipButton, findsOneWidget);
    });

    testWidgets('a double tap on Correct does not skip the next question unseen', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true, width: 600); // wide enough for the buttons side by side
      await tester.tap(tellButton);
      await tester.pump();
      var tapPosition = tester.getCenter(correctButton);
      await tester.tapAt(tapPosition);
      await tester.pump(); // the next question is shown, Skip sits where Correct was
      expect(skipButton, findsOneWidget);
      expect(tester.getRect(skipButton).contains(tapPosition), isTrue);
      var nextQuest = view.questData;
      await tester.tapAt(tapPosition);
      await tester.pump();

      expect(view.questOkCounter, 1);
      expect(view.learnedAssociationKeysThisSession, isEmpty);
      expect(appRuntimeData.associationsLearned.forwardsLearned[keyValueId], isNull);
      expect(view.questData, same(nextQuest)); // still waiting for the user
      expect(skipButton, findsOneWidget);

      // later Skip works again
      await tester.pump(const Duration(milliseconds: kLearningSkipLockMillis));
      await tester.tapAt(tapPosition);
      await tester.pump();
      expect(view.questOkCounter, 2);
      expect(view.learnedAssociationKeysThisSession, {nextQuest.questKey});
    });

    testWidgets('a second tap on Correct before the view is rebuilt does not rate the next question', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true);
      await tester.tap(tellButton);
      await tester.pump();
      await tester.tap(correctButton);
      var nextQuest = view.questData;
      await tester.tap(correctButton); // the button of the first quest is still in the tree, no frame was built yet
      await tester.pump();

      expect(view.questOkCounter, 1);
      expect(view.questData, same(nextQuest));
      expect(view.questData.actualAnswer, isNull);
      expect(skipButton, findsOneWidget);
    });

    testWidgets('Skip is saved as learned and counted in the footer progress', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true);
      var firstKey = view.questData.questKey;
      var fieldId = view.questData.knowledgeFieldId;
      expect(find.textContaining('| 0 | 0', findRichText: true), findsOneWidget);
      await tester.tap(skipButton);
      await tester.pump();
      expect(appRuntimeData.associationsLearned.forwardsLearned[fieldId], [firstKey]);
      expect(find.textContaining('| 1 | 0', findRichText: true), findsOneWidget);
    });

    testWidgets('a long answer is cut and a tap on it shows the full text', (tester) async {
      await pumpExecution(tester, longAnswers, learning: true);
      await tester.tap(tellButton);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expectTruncatedTextsFullyVisible(tester);
      expectAnswerTextsInsideTheirBoxes(tester);
      await tester.tap(find.textContaining(kTruncSuffix, findRichText: true));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });

  group('backwards with ambiguous values', () {
    final ambiguousAnswers = ['A', 'A', 'A', 'B', 'C', 'D'];

    testWidgets('the drawn key is the only correct answer offered', (tester) async {
      var view = await pumpExecution(tester, ambiguousAnswers, direction: DirectionMode.backwards);
      var field = appRuntimeData.knowledgeFields.single;
      for (var i = 0; i < 20; i++) {
        var quest = view.questData;
        expect(quest.directionReversed, isTrue);
        expect(quest.associationKeys, [quest.correctAnswer]);
        expect(field.keyValuePairs[quest.correctAnswer], quest.questKey);
        var offeredWithAskedValue = quest.possibleAnswers.where((key) => field.keyValuePairs[key] == quest.questKey);
        expect(offeredWithAskedValue, [quest.correctAnswer]);
        expect(quest.possibleAnswers, hasLength(4));
        await tester.tap(find.text(quest.correctAnswer));
        await tester.pump(const Duration(seconds: 10));
        expect(tester.takeException(), isNull);
        if (view.keyValueActiveSubgroup.isEmpty && view.keyValuePassiveSubgroup.isEmpty) break;
      }
    });

    testWidgets('training ends with all associations learned', (tester) async {
      var view = await pumpExecution(tester, ambiguousAnswers, direction: DirectionMode.backwards);
      for (var i = 0; i < 100 && (view.keyValueActiveSubgroup.isNotEmpty || view.keyValuePassiveSubgroup.isNotEmpty); i++) {
        await tester.tap(find.text(view.questData.correctAnswer));
        await tester.pump(const Duration(seconds: 10));
      }
      expect(view.keyValueActiveSubgroup, isEmpty);
      expect(view.keyValuePassiveSubgroup, isEmpty);
      expect(view.learnedAssociationKeysThisSession.toSet(), List.generate(6, (i) => 'key $i').toSet());
      expect(appRuntimeData.associationsLearned.backwardsLearned[keyValueId]!.toSet(), List.generate(6, (i) => 'key $i').toSet());
    });

    testWidgets('few keys with another value give fewer answers', (tester) async {
      var view = await pumpExecution(tester, ['A', 'A', 'A', 'A', 'B', 'C'], direction: DirectionMode.backwards, numberOfAnswersInQuest: 9);
      var field = appRuntimeData.knowledgeFields.single;
      var quest = view.questData;
      var keysWithOtherValue = field.keyValuePairs.keys.where((key) => field.keyValuePairs[key] != quest.questKey).length;
      expect(quest.possibleAnswers, hasLength(1 + keysWithOtherValue));
    });

    testWidgets('a wrong answer is collected for the drawn key', (tester) async {
      var view = await pumpExecution(tester, ambiguousAnswers, direction: DirectionMode.backwards);
      var quest = view.questData;
      var wrongAnswer = quest.possibleAnswers.firstWhere((answer) => answer != quest.correctAnswer);
      await tester.tap(find.text(wrongAnswer));
      await tester.pump(const Duration(seconds: 10));
      expect(view.wrongAssociationsThisSession.single.key, quest.correctAnswer);
      expect(view.wrongAnswered.keys, [quest.correctAnswer]);
    });

    testWidgets('learning asks a value once for all its keys and shows all of them numbered', (tester) async {
      var view = await pumpExecution(tester, ambiguousAnswers, learning: true, direction: DirectionMode.backwards);
      String lastValue = '';
      for (var i = 0; i < 20 && view.questData.questKey != 'A'; i++) {
        expect(view.questData.questKey, isNot(lastValue)); // never the same value twice in a row
        lastValue = view.questData.questKey;
        await tester.tap(find.widgetWithText(ElevatedButton, textExecutionTellButton));
        await tester.pump();
        await tester.tap(find.widgetWithText(ElevatedButton, textExecutionWrongButton));
        await tester.pump();
      }
      var quest = view.questData;
      expect(quest.questKey, 'A');
      expect(quest.associationKeys, ['key 0', 'key 1', 'key 2']);
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionTellButton));
      await tester.pump();
      expect(find.textContaining('1. key 0, 2. key 1, 3. key 2', findRichText: true), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionCorrectButton));
      await tester.pump();
      expect(view.questOkCounter, 1);
      for (var key in ['key 0', 'key 1', 'key 2']) {
        expect(view.keysNumberCorrectlyAnsweredInSequence[key] ?? 0, greaterThan(0), reason: key);
      }
    });

    testWidgets('learning mixed: the group fixes the direction of its keys, keys fixed forwards stay out', (tester) async {
      var view = await pumpExecution(tester, ambiguousAnswers, learning: true, direction: DirectionMode.mixed,
          beforeFirstQuest: (view) {
            // key 0 was asked forwards before, key 1 backwards, key 2 not yet: the first quest is key 1
            var all = Map.of(view.keyValueActiveSubgroup)..addAll(view.keyValuePassiveSubgroup);
            view.keyValueActiveSubgroup..clear()..['key 1'] = 'A';
            view.keyValuePassiveSubgroup..clear()..addAll(all)..remove('key 1');
            view.keysNumberCorrectlyAnsweredDirection..['key 0'] = false..['key 1'] = true;
          });
      var quest = view.questData;
      expect(quest.directionReversed, isTrue);
      expect(quest.questKey, 'A');
      expect(quest.associationKeys, ['key 1', 'key 2']);
      expect(view.keysNumberCorrectlyAnsweredDirection['key 2'], isTrue);
      expect(view.keysNumberCorrectlyAnsweredDirection['key 0'], isFalse);

      // all keys of the value are shown, also the one asked forwards
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionTellButton));
      await tester.pump();
      expect(find.textContaining('1. key 0, 2. key 1, 3. key 2', findRichText: true), findsOneWidget);

      // later quests keep the fixed directions
      for (var i = 0; i < 30; i++) {
        await tester.tap(find.widgetWithText(ElevatedButton, textExecutionWrongButton));
        await tester.pump();
        quest = view.questData;
        for (var key in quest.associationKeys) {
          if (view.keysNumberCorrectlyAnsweredDirection.containsKey(key)) {
            expect(quest.directionReversed, view.keysNumberCorrectlyAnsweredDirection[key], reason: key);
          }
        }
        expect(quest.directionReversed && quest.associationKeys.contains('key 0'), isFalse);
        await tester.tap(find.widgetWithText(ElevatedButton, textExecutionTellButton));
        await tester.pump();
      }
    });

    testWidgets('learning skips all keys of a value at once', (tester) async {
      var view = await pumpExecution(tester, ambiguousAnswers, learning: true, direction: DirectionMode.backwards);
      for (var i = 0; i < 20 && view.questData.questKey != 'A'; i++) {
        await tester.tap(find.widgetWithText(ElevatedButton, textExecutionTellButton));
        await tester.pump();
        await tester.tap(find.widgetWithText(ElevatedButton, textExecutionWrongButton));
        await tester.pump();
      }
      expect(view.questData.questKey, 'A');
      await tester.pump(const Duration(milliseconds: kLearningSkipLockMillis)); // Skip ignores taps right after a new quest
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionSkipButton));
      await tester.pump();
      expect(view.learnedAssociationKeysThisSession, containsAll(['key 0', 'key 1', 'key 2']));
      for (var key in ['key 0', 'key 1', 'key 2']) {
        expect(view.keyValueActiveSubgroup.containsKey(key) || view.keyValuePassiveSubgroup.containsKey(key), isFalse, reason: key);
      }
    });
  });

  group('mixed directions', () {
    final answers = List.generate(4, (i) => 'answer $i');
    final allKeys = List.generate(4, (i) => 'key $i').toSet();

    Future<void> answerCorrectlyUntilDone(WidgetTester tester, ExecutionSession view, Set<bool> askedDirections) async {
      for (var i = 0; i < 300 && (view.keyValueActiveSubgroup.isNotEmpty || view.keyValuePassiveSubgroup.isNotEmpty); i++) {
        askedDirections.add(view.questData.directionReversed);
        await tester.tap(find.text(view.questData.correctAnswer));
        await tester.pump(const Duration(seconds: 10));
      }
    }

    testWidgets('training goes on until every association is learned in both directions', (tester) async {
      var view = await pumpExecution(tester, answers, direction: DirectionMode.mixed);
      var askedDirections = <bool>{};
      await answerCorrectlyUntilDone(tester, view, askedDirections);

      expect(view.keyValueActiveSubgroup, isEmpty);
      expect(view.keyValuePassiveSubgroup, isEmpty);
      expect(askedDirections, {false, true});
      expect(appRuntimeData.associationsLearned.forwardsLearned[keyValueId]!.toSet(), allKeys);
      expect(appRuntimeData.associationsLearned.backwardsLearned[keyValueId]!.toSet(), allKeys);
      expect(view.getLearnedThisSession(false), 4);
      expect(view.getLearnedThisSession(true), 4);
    });

    testWidgets('only the direction which is not learned yet is asked', (tester) async {
      await pumpExecution(tester, answers, direction: DirectionMode.mixed);
      // forwards was learned before: a new execution asks backwards only
      appRuntimeData.associationsLearned.forwardsLearned[keyValueId] = List.of(allKeys);
      var field = appRuntimeData.knowledgeFields.single;
      var view = newSession(knowledgeFields: [field], execConfig: const TrainingConfig(DirectionMode.mixed, TrainingMode.muchKnowledge));
      await tester.pumpWidget(MaterialApp(home: AssTraExecutionView(session: view)));
      await tester.pump();

      var askedDirections = <bool>{};
      await answerCorrectlyUntilDone(tester, view, askedDirections);
      expect(askedDirections, {true});
      expect(appRuntimeData.associationsLearned.backwardsLearned[keyValueId]!.toSet(), allKeys);
    });

    testWidgets('a skipped direction is saved, the other one is still asked', (tester) async {
      var view = await pumpExecution(tester, answers, learning: true, direction: DirectionMode.mixed);
      var key = view.questData.associationKeys.single;
      var skippedDirection = view.questData.directionReversed;
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionSkipButton));
      await tester.pump();

      var learned = appRuntimeData.associationsLearned;
      expect((skippedDirection ? learned.backwardsLearned : learned.forwardsLearned)[keyValueId], [key]);
      expect((skippedDirection ? learned.forwardsLearned : learned.backwardsLearned)[keyValueId], isNull);
      expect(view.keyValueActiveSubgroup.containsKey(key) || view.keyValuePassiveSubgroup.containsKey(key), isTrue);
      expect(view.keysNumberCorrectlyAnsweredDirection[key], ! skippedDirection);
    });
  });

  testWidgets('a game with several knowledge fields with different keys asks quests of all of them', (tester) async {
    await pumpExecution(tester, List.generate(4, (i) => 'answer $i'));
    var second = KnowledgeField('Area', 'Other', 'Thing', KnowledgeFieldType.oneWay.name, '', '', id: 'fOtherThing');
    for (var i = 0; i < 4; i++) {
      second.addKeyValuePair('other $i', 'thing $i');
    }
    appRuntimeData.knowledgeFields.add(second);
    var view = newSession(knowledgeFields: appRuntimeData.knowledgeFields,
                                   execConfig: const MatchConfig(DirectionMode.forwards, 100));
    await tester.pumpWidget(MaterialApp(home: AssTraExecutionView(session: view)));
    await tester.pump();

    var askedFields = <String>{};
    for (var i = 0; i < 20; i++) {
      askedFields.add(view.questData.knowledgeFieldId);
      await tester.tap(find.text(view.questData.correctAnswer));
      await tester.pump(const Duration(seconds: 10));
      expect(tester.takeException(), isNull);
    }
    expect(askedFields, {keyValueId, 'fOtherThing'});
  });

  group('wrong associations', () {
    final shortAnswers = List.generate(4, (i) => 'answer $i');

    Future<void> rateWrong(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionTellButton));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionWrongButton));
      await tester.pump();
    }

    Future<void> rateCorrect(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionTellButton));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionCorrectButton));
      await tester.pump();
    }

    for (var game in PlayingMode.values) {
      testWidgets('a wrong answer in a game (${game.name}) is collected for the session and as recent error', (tester) async {
        var view = await pumpExecution(tester, shortAnswers, game: game);
        var quest = view.questData;
        var wrongAnswer = quest.possibleAnswers.firstWhere((answer) => answer != quest.correctAnswer);
        await tester.tap(find.text(wrongAnswer));
        await tester.pump(const Duration(seconds: 10)); // the result is shown for a moment

        expect(view.wrongAssociationsThisSession, hasLength(1));
        expect(view.wrongAssociationsThisSession.single.knowledgeFieldId, keyValueId);
        expect(view.wrongAssociationsThisSession.single.key, quest.questKey);
        expect(view.wrongAssociationsThisSession.single.value, quest.correctAnswer);
        expect(view.wrongAssociationsThisSession.single.reversed, isFalse);
        expect(appRuntimeData.recentErrors[keyValueId], errorsOf([quest.questKey]));
      });
    }

    testWidgets('a wrong answer in training is collected for the session only, not as recent error', (tester) async {
      var view = await pumpExecution(tester, shortAnswers);
      var quest = view.questData;
      var wrongAnswer = quest.possibleAnswers.firstWhere((answer) => answer != quest.correctAnswer);
      await tester.tap(find.text(wrongAnswer));
      await tester.pump(const Duration(seconds: 10)); // the result is shown for a moment

      expect(view.wrongAssociationsThisSession, hasLength(1));
      expect(view.wrongAssociationsThisSession.single.key, quest.questKey);
      expect(appRuntimeData.recentErrors, isEmpty);
    });

    testWidgets('a wrong answer in learning is collected for the session only, not as recent error', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true);
      await rateWrong(tester);

      expect(view.wrongAssociationsThisSession, hasLength(1));
      expect(appRuntimeData.recentErrors, isEmpty);
    });

    testWidgets('an association answered wrong several times is collected once', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true);
      var askedKeys = <String>{};
      for (var i = 0; i < 10; i++) {
        askedKeys.add(view.questData.questKey);
        await rateWrong(tester);
      }
      expect(askedKeys.length, lessThan(10)); // some keys were asked more than once
      expect(view.wrongAssociationsThisSession.map((e) => e.key).toSet(), askedKeys);
      expect(view.wrongAssociationsThisSession, hasLength(askedKeys.length));
      expect(appRuntimeData.recentErrors, isEmpty); // learning collects no recent errors
    });

    testWidgets('wrong, wrong, correct: one association in the session while it lasts, none left, not listed for the session either', (tester) async {
      var view = await pumpExecution(tester, ['answer 0'], learning: true); // one association: asked again and again
      await rateWrong(tester);
      await rateWrong(tester);
      expect(view.wrongAssociationsThisSession, hasLength(1));

      await rateCorrect(tester);
      expect(appRuntimeData.recentErrors, isEmpty);
      expect(view.wrongAssociationsThisSession, isEmpty);
    });

    testWidgets('wrong, correct, wrong: forgotten after the correct answer, listed again after the next wrong one', (tester) async {
      var view = await pumpExecution(tester, ['answer 0'], learning: true);
      await rateWrong(tester);
      await rateCorrect(tester);
      expect(view.wrongAssociationsThisSession, isEmpty);
      expect(appRuntimeData.recentErrors, isEmpty);

      await rateWrong(tester);
      expect(view.wrongAssociationsThisSession, hasLength(1));
      expect(appRuntimeData.recentErrors, isEmpty);
    });

    testWidgets('a skip forgets the wrong answer of its association in the session', (tester) async {
      var view = await pumpExecution(tester, ['answer 0'], learning: true);
      await rateWrong(tester);
      expect(view.wrongAssociationsThisSession, hasLength(1));
      await tester.pump(const Duration(milliseconds: kLearningSkipLockMillis)); // a new quest: Skip is locked for a moment
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionSkipButton));
      await tester.pump();

      expect(view.wrongAssociationsThisSession, isEmpty);
      expect(appRuntimeData.recentErrors, isEmpty);
    });

    testWidgets('a correct answer in a game resolves the recent error of its direction only', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, game: PlayingMode.match, direction: DirectionMode.mixed);
      var quest = view.questData;
      var key = quest.associationKeys.single;
      var askedDirection = quest.directionReversed;
      appRuntimeData.recentErrors = {keyValueId: [...errorsOf([key]), ...errorsOf([key], reversed: true)]};

      await tester.tap(find.text(quest.correctAnswer));
      await tester.pump(const Duration(seconds: 10)); // the result is shown for a moment
      expect(appRuntimeData.recentErrors[keyValueId], errorsOf([key], reversed: ! askedDirection));
    });

    testWidgets('a correct answer in training leaves the recent errors alone', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, direction: DirectionMode.mixed);
      var quest = view.questData;
      var key = quest.associationKeys.single;
      var errors = [...errorsOf([key]), ...errorsOf([key], reversed: true)];
      appRuntimeData.recentErrors = {keyValueId: errors};

      await tester.tap(find.text(quest.correctAnswer));
      await tester.pump(const Duration(seconds: 10)); // the result is shown for a moment
      expect(appRuntimeData.recentErrors[keyValueId], errors);
    });

    testWidgets('a wrong answer in learning leaves the recent error of the other direction alone', (tester) async {
      var view = await pumpExecution(tester, ['answer 0'], learning: true, direction: DirectionMode.mixed);
      appRuntimeData.recentErrors = {keyValueId: errorsOf(['key 0'], reversed: ! view.questData.directionReversed)};
      await rateWrong(tester);

      expect(appRuntimeData.recentErrors[keyValueId], errorsOf(['key 0'], reversed: ! view.questData.directionReversed));
      expect(view.wrongAssociationsThisSession.map((error) => error.reversed), [view.questData.directionReversed]);
    });

    testWidgets('skipping an association in learning leaves its recent error alone', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true);
      appRuntimeData.recentErrors = {keyValueId: errorsOf(['key 0', 'key 1', 'key 2', 'key 3'])};
      var skippedKey = view.questData.associationKeys.single;
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionSkipButton));
      await tester.pump();

      expect(appRuntimeData.hasRecentError(keyValueId, skippedKey, false), isTrue);
      expect(appRuntimeData.recentErrors[keyValueId], hasLength(4));
    });

    testWidgets('a wrong answer in backwards direction is collected in forward orientation', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true, direction: DirectionMode.backwards);
      var quest = view.questData;
      expect(quest.directionReversed, isTrue);
      await rateWrong(tester);

      expect(view.wrongAssociationsThisSession.single.key, quest.correctAnswer);
      expect(view.wrongAssociationsThisSession.single.value, quest.questKey);
      expect(view.wrongAssociationsThisSession.single.key, startsWith('key '));
      expect(view.wrongAssociationsThisSession.single.reversed, isTrue);
      expect(appRuntimeData.recentErrors, isEmpty);
    });

    testWidgets('learning backwards: a wrong rated value is collected for all keys sharing it', (tester) async {
      var view = await pumpExecution(tester, ['A', 'A', 'B', 'C'], learning: true, direction: DirectionMode.backwards);
      for (var i = 0; i < 20 && view.questData.questKey != 'A'; i++) {
        await rateWrong(tester);
      }
      expect(view.questData.questKey, 'A');
      await rateWrong(tester);
      expect(view.wrongAssociationsThisSession.where((e) => e.value == 'A').map((e) => e.key).toSet(), {'key 0', 'key 1'});
    });

    testWidgets('recent errors mode asks the recent errors only, answers come from the complete field', (tester) async {
      await pumpExecution(tester, List.generate(12, (i) => 'answer $i'), learning: false);
      var original = appRuntimeData.knowledgeFields.single;
      appRuntimeData.recentErrors = {original.id: errorsOf(['key 3', 'key 7'])};
      var view = newSession(knowledgeFields: [appRuntimeData.createRecentErrorsField(original.id)],
                                     execConfig: const TrainingConfig(DirectionMode.forwards, TrainingMode.muchKnowledge),
                                     recentErrorsMode: true);
      await tester.pumpWidget(MaterialApp(home: AssTraExecutionView(session: view)));
      await tester.pump();

      expect(['key 3', 'key 7'], contains(view.questData.questKey));
      expect(view.questData.possibleAnswers, hasLength(4)); // the reduced field alone has two values only
    });

    testWidgets('recent errors mode shows wrong answers in the session, but leaves the recent errors unchanged', (tester) async {
      await pumpExecution(tester, List.generate(12, (i) => 'answer $i'));
      var original = appRuntimeData.knowledgeFields.single;
      appRuntimeData.recentErrors = {original.id: errorsOf(['key 3', 'key 7'])};
      var view = newSession(knowledgeFields: [appRuntimeData.createRecentErrorsField(original.id)],
                                     execConfig: const LearningConfig(DirectionMode.forwards, TrainingMode.muchKnowledge),
                                     recentErrorsMode: true);
      await tester.pumpWidget(MaterialApp(home: AssTraExecutionView(session: view)));
      await tester.pump();

      var askedKey = view.questData.questKey;
      await rateWrong(tester);

      expect(view.wrongAssociationsThisSession.single.key, askedKey);
      expect(appRuntimeData.recentErrors, {original.id: errorsOf(['key 3', 'key 7'])});
    });

    testWidgets('recent errors mode: the last quest of an association decides whether it is removable', (tester) async {
      await pumpExecution(tester, List.generate(12, (i) => 'answer $i'));
      var original = appRuntimeData.knowledgeFields.single;
      appRuntimeData.recentErrors = {original.id: errorsOf(['key 3', 'key 7'])};
      var view = newSession(knowledgeFields: [appRuntimeData.createRecentErrorsField(original.id)],
                                     execConfig: const LearningConfig(DirectionMode.forwards, TrainingMode.muchKnowledge),
                                     recentErrorsMode: true);
      await tester.pumpWidget(MaterialApp(home: AssTraExecutionView(session: view)));
      await tester.pump();

      // with two associations, they are asked alternately
      var firstKey = view.questData.questKey;
      await rateWrong(tester);
      var secondKey = view.questData.questKey;
      expect(secondKey, isNot(firstKey));
      await rateCorrect(tester);
      expect(view.questData.questKey, firstKey);
      await rateCorrect(tester);
      expect(view.questData.questKey, secondKey);
      await rateWrong(tester);

      var removable = view.getRemovableRecentErrors();
      expect(removable, hasLength(1));
      expect(removable.single.knowledgeFieldId, original.id);
      expect(removable.single.key, firstKey);
      expect(removable.single.value, original.keyValuePairs[firstKey]);
      expect(removable.single.reversed, isFalse);
    });

    testWidgets('recent errors mode asks only the directions with a recent error', (tester) async {
      await pumpExecution(tester, List.generate(12, (i) => 'answer $i'), direction: DirectionMode.mixed);
      var original = appRuntimeData.knowledgeFields.single;
      // key 3 was answered wrong when asked backwards, key 7 when asked forwards
      appRuntimeData.recentErrors = {original.id: [...errorsOf(['key 3'], reversed: true), ...errorsOf(['key 7'])]};
      var view = newSession(knowledgeFields: [appRuntimeData.createRecentErrorsField(original.id)],
                                     execConfig: const LearningConfig(DirectionMode.mixed, TrainingMode.muchKnowledge),
                                     recentErrorsMode: true);
      await tester.pumpWidget(MaterialApp(home: AssTraExecutionView(session: view)));
      await tester.pump();

      var asked = <RecentErrorId>{};
      for (var i = 0; i < 30 && (view.keyValueActiveSubgroup.isNotEmpty || view.keyValuePassiveSubgroup.isNotEmpty); i++) {
        asked.add((key: view.questData.associationKeys.single, reversed: view.questData.directionReversed));
        await rateCorrect(tester);
      }
      expect(asked, {(key: 'key 3', reversed: true), (key: 'key 7', reversed: false)});
      expect(view.keyValueActiveSubgroup, isEmpty);
      expect(view.keyValuePassiveSubgroup, isEmpty);
    });

    testWidgets('recent errors mode leaves out the keys without a recent error in the chosen direction', (tester) async {
      await pumpExecution(tester, List.generate(12, (i) => 'answer $i'), direction: DirectionMode.mixed);
      var original = appRuntimeData.knowledgeFields.single;
      appRuntimeData.recentErrors = {original.id: [...errorsOf(['key 3'], reversed: true), ...errorsOf(['key 7'])]};
      var view = newSession(knowledgeFields: [appRuntimeData.createRecentErrorsField(original.id)],
                                     execConfig: const TrainingConfig(DirectionMode.forwards, TrainingMode.muchKnowledge),
                                     recentErrorsMode: true);
      await tester.pumpWidget(MaterialApp(home: AssTraExecutionView(session: view)));
      await tester.pump();

      expect(view.questData.questKey, 'key 7');
      expect(view.keyValueActiveSubgroup.keys.followedBy(view.keyValuePassiveSubgroup.keys).toSet(), {'key 7'});
    });

    for (var direction in [DirectionMode.forwards, DirectionMode.backwards]) {
      testWidgets('recent errors mode: the footer shows the progress of this execution (${direction.name})', (tester) async {
        await pumpExecution(tester, List.generate(12, (i) => 'answer $i'), direction: direction);
        var original = appRuntimeData.knowledgeFields.single;
        appRuntimeData.recentErrors = {original.id: errorsOf(['key 3', 'key 7'], reversed: direction == DirectionMode.backwards)};
        var view = newSession(knowledgeFields: [appRuntimeData.createRecentErrorsField(original.id)],
                                       execConfig: LearningConfig(direction, TrainingMode.muchKnowledge),
                                       recentErrorsMode: true);
        await tester.pumpWidget(MaterialApp(home: AssTraExecutionView(session: view)));
        await tester.pump();
        Finder footer(String text) => find.textContaining(RegExp('^${RegExp.escape(text)}\\s*\$'), findRichText: true);
        expect(footer('2 | 0 | 0'), findsOneWidget);

        // the two associations are asked alternately, the first one is learned with its third correct answer
        for (var i = 0; i < 5; i++) {
          await tester.tap(find.widgetWithText(ElevatedButton, textExecutionTellButton));
          await tester.pump();
          await tester.tap(find.widgetWithText(ElevatedButton, textExecutionCorrectButton));
          await tester.pump();
        }
        expect(footer(direction == DirectionMode.forwards ? '2 | 1 | 0' : '2 | 0 | 1'), findsOneWidget);
        expect(appRuntimeData.associationsLearned.forwardsLearned[original.id], isNull); // still not saved
        expect(appRuntimeData.associationsLearned.backwardsLearned[original.id], isNull);
      });
    }

    testWidgets('outside recent errors mode nothing is removable', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true);
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionTellButton));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionCorrectButton));
      await tester.pump();
      expect(view.getRemovableRecentErrors(), isEmpty);
    });
  });

  group('everything already learned', () {
    Future<ExecutionSession> pumpAllLearned(WidgetTester tester, DirectionMode direction) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      var field = fieldWithAnswers(List.generate(4, (i) => 'answer $i'), 'What is <X>?', type: KnowledgeFieldType.twoWay.name);
      var keys = field.keyValuePairs.keys.toList();
      appRuntimeData = AssTraRuntimeData(false, AssTraConfig.fromString(""), AppLastValueSetting.fromString(""), [field], {},
          EndlessQuizProperties.fromString(""), AssociationsLearned());
      appRuntimeData.associationsLearned.forwardsLearned[field.id] = List.of(keys);
      appRuntimeData.associationsLearned.backwardsLearned[field.id] = List.of(keys);
      var view = newSession(knowledgeFields: [field], execConfig: TrainingConfig(direction, TrainingMode.muchKnowledge));
      await tester.pumpWidget(MaterialApp(home: AssTraExecutionView(session: view)));
      await tester.pump();
      return view;
    }

    final resetButton = find.widgetWithText(ElevatedButton, textExecutionResetLearnedButton);

    testWidgets('shows a hint and the reset button instead of an empty result', (tester) async {
      await pumpAllLearned(tester, DirectionMode.forwards);
      expect(find.text(textExecutionAllLearnedForwards), findsOneWidget);
      expect(resetButton, findsOneWidget);
    });

    testWidgets('has the headers and the knowledge field line of the start page and colored buttons', (tester) async {
      await pumpAllLearned(tester, DirectionMode.forwards);
      expect(find.text(textStartdialogTitle), findsOneWidget);
      expect(find.text('Area'), findsOneWidget);
      expect(find.textContaining('${textStartdialogFieldInfo}Key - Value (4)', findRichText: true), findsOneWidget);

      Color? background(Finder button) => tester.widget<ElevatedButton>(button).style?.backgroundColor?.resolve({});
      expect(background(resetButton), Colors.orange.shade800);
      expect(background(find.widgetWithText(ElevatedButton, textExecutionBackButton)), Colors.blue.shade700);
    });

    for (var direction in DirectionMode.values) {
      testWidgets('reset deletes the learned state of the chosen direction(s) (${direction.name})', (tester) async {
        var view = await pumpAllLearned(tester, direction);
        var fieldId = view.knowledgeFields.single.id;
        await tester.tap(resetButton);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.text('Yes, do it!'));
        await tester.pump();
        await tester.pumpAndSettle();

        var learned = appRuntimeData.associationsLearned;
        expect(learned.forwardsLearned[fieldId] == null, direction != DirectionMode.backwards);
        expect(learned.backwardsLearned[fieldId] == null, direction != DirectionMode.forwards);
        expect(find.text(textExecutionAllLearnedTitle), findsNothing);
        expect(find.byType(InkWell), findsWidgets); // the quests of the deleted direction are asked
      });
    }

    testWidgets('cancelling the reset keeps the learned state', (tester) async {
      var view = await pumpAllLearned(tester, DirectionMode.forwards);
      await tester.tap(resetButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('No, cancel.'));
      await tester.pumpAndSettle();
      expect(appRuntimeData.associationsLearned.forwardsLearned[view.knowledgeFields.single.id], hasLength(4));
      expect(find.text(textExecutionAllLearnedTitle), findsOneWidget);
    });
  });

  group('race', () {
    Future<ExecutionSession> pumpRace(WidgetTester tester, {int seconds = 10}) async {
      await pumpExecution(tester, List.generate(4, (i) => 'answer $i')); // prepares the runtime data
      var field = appRuntimeData.knowledgeFields.single;
      appRuntimeData.appHallOfFameData[field.id] = [];
      appRuntimeData.appHallOfFameData[field.knowledgeArea] = [];
      var session = newSession(knowledgeFields: [field], execConfig: RaceConfig(DirectionMode.forwards, seconds));
      await tester.pumpWidget(MaterialApp(home: AssTraExecutionView(session: session)));
      await tester.pump();
      return session;
    }

    final resultView = find.byType(AssTraExecResultView);

    testWidgets('the countdown shows the time left', (tester) async {
      var session = await pumpRace(tester, seconds: 65);
      expect(session.timerDuration, const Duration(seconds: 65));
      await tester.pump(const Duration(seconds: 5));
      expect(session.timerDuration, const Duration(seconds: 60));
      expect(resultView, findsNothing);
    });

    testWidgets('the countdown stands still while the app is in the background and goes on when it is back', (tester) async {
      var session = await pumpRace(tester, seconds: 10);
      await tester.pump(const Duration(seconds: 2));
      expect(session.timerDuration, const Duration(seconds: 8));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 5));
      expect(session.timerDuration, const Duration(seconds: 8));
      expect(session.pausedAt, isNotNull);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 3));
      expect(session.timerDuration, const Duration(seconds: 5));
      expect(session.pausedAt, isNull);
    });

    testWidgets('the results are shown as soon as the time is up, without another answer', (tester) async {
      await pumpRace(tester, seconds: 3);
      await tester.pump(const Duration(seconds: 2));
      expect(resultView, findsNothing);

      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(resultView, findsOneWidget);
      expect(find.byType(AssTraExecutionView), findsNothing); // there is no quest to go back to
    });

    testWidgets('a quest shown but not answered when the time is up is not counted', (tester) async {
      var session = await pumpRace(tester, seconds: 10);
      await tester.tap(find.text(session.questData.correctAnswer));
      await tester.pump(const Duration(seconds: 2)); // the answer was shown, a second quest is shown now
      expect(session.questCounter, 2);

      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();

      expect(resultView, findsOneWidget);
      var result = tester.widget<AssTraExecResultView>(resultView).execResult;
      expect(result.questsDone, 1);
      expect(result.questsOk, 1);
    });

    testWidgets('an answer which is shown when the time is up is counted, the results appear once', (tester) async {
      var session = await pumpRace(tester, seconds: 5);
      await tester.pump(const Duration(seconds: 4, milliseconds: 500));
      await tester.tap(find.text(session.questData.correctAnswer)); // the next quest would follow 1 second later
      await tester.pump(const Duration(milliseconds: 600)); // the time is up now
      await tester.pumpAndSettle(const Duration(seconds: 2)); // the delayed next quest finds the game over
      await tester.pump(const Duration(seconds: 5));

      expect(tester.takeException(), isNull);
      expect(resultView, findsOneWidget);
      var result = tester.widget<AssTraExecResultView>(resultView).execResult;
      expect(result.questsDone, 1);
      expect(result.questsOk, 1);
    });

    testWidgets('leaving the game stops the countdown at once', (tester) async {
      var session = await pumpRace(tester, seconds: 10);
      await tester.pump(const Duration(seconds: 2));

      // the view is gone: no time passes afterwards, a countdown still running makes the test fail for a pending timer
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));

      expect(session.timerDuration, const Duration(seconds: 8));
    });

    testWidgets('a countdown which is still running after the view is gone does no harm', (tester) async {
      var session = await pumpRace(tester, seconds: 10);
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));

      await tester.pump(const Duration(seconds: 20));

      expect(tester.takeException(), isNull);
      expect(session.timerDuration, const Duration(seconds: 10));
    });

    testWidgets('answers after the time is up are ignored', (tester) async {
      var session = await pumpRace(tester, seconds: 2);
      var quest = session.questData;
      session.tickCountdown();
      session.tickCountdown(); // the time is up, the view has not been told yet
      await tester.tap(find.text(quest.correctAnswer));
      await tester.pump();

      expect(quest.actualAnswer, isNull);
      expect(session.questOkCounter, 0);
    });
  });

  group('execution session', () {
    ExecutionSession newRace(int seconds) {
      var field = fieldWithAnswers(List.generate(4, (i) => 'answer $i'), 'What is <X>?');
      appRuntimeData = AssTraRuntimeData(false, AssTraConfig.fromString(""), AppLastValueSetting.fromString(""), [field], {},
          EndlessQuizProperties.fromString(""), AssociationsLearned());
      return newSession(knowledgeFields: [field], execConfig: RaceConfig(DirectionMode.forwards, seconds));
    }

    test('the time away from the app is no duration of the execution', () async {
      var session = newRace(5);
      var start = session.startTimestamp;
      session.pause();
      session.pause(); // a second step into the background does not move the start of the pause
      var pausedAt = session.pausedAt!;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      session.resume();
      expect(session.pausedAt, isNull);
      expect(session.startTimestamp - start, greaterThanOrEqualTo(DateTime.now().millisecondsSinceEpoch - pausedAt - 20));
      expect(session.startTimestamp - start, greaterThanOrEqualTo(50));
      session.resume(); // not paused: nothing changes
      expect(session.startTimestamp - start, lessThan(1000));
    });

    test('a race counts down to 0 and then is over', () {
      var session = newRace(2);
      expect(session.timerDuration, const Duration(seconds: 2));
      expect(session.tickCountdown(), isFalse);
      expect(session.timerDuration, const Duration(seconds: 1));
      expect(session.checkPlayingDone(), isFalse);

      expect(session.tickCountdown(), isTrue);
      expect(session.timerDuration, Duration.zero);
      expect(session.checkPlayingDone(), isTrue);
      expect(session.tickCountdown(), isTrue);
      expect(session.timerDuration, Duration.zero); // never below 0
    });

    test('the quest which is open when the time is up is not a quest done', () {
      var session = newRace(1);
      session.beginQuestIfNeeded();
      expect(session.questsDone, 1);

      session.tickCountdown();

      expect(session.questsDone, 0);
    });

    test('an answered quest is a quest done when the time is up', () {
      var session = newRace(1);
      session.beginQuestIfNeeded();
      session.storeAnswer(session.questData.correctAnswer);

      session.tickCountdown();

      expect(session.questsDone, 1);
      expect(session.createResult().questsOk, 1);
    });

    group('associations counted in the result', () {
      ExecutionSession newTraining(DirectionMode direction) {
        var field = fieldWithAnswers(List.generate(4, (i) => 'answer $i'), 'What is <X>?',
            type: direction == DirectionMode.forwards ? KnowledgeFieldType.oneWay.name : KnowledgeFieldType.twoWay.name);
        appRuntimeData = AssTraRuntimeData(false, AssTraConfig.fromString(""), AppLastValueSetting.fromString(""), [field], {},
            EndlessQuizProperties.fromString(""), AssociationsLearned());
        var session = newSession(knowledgeFields: [field], execConfig: TrainingConfig(direction, TrainingMode.muchKnowledge));
        session.beginQuestIfNeeded();
        return session;
      }

      /// the first [wrongAnswers] quests are answered wrong, then everything is answered correctly until nothing is left to ask
      void answerUntilDone(ExecutionSession session, {int wrongAnswers = 0}) {
        for (var i = 0; i < 500 && ! session.hasNothingToAsk(); i++) {
          session.storeAnswer(i < wrongAnswers ? 'not an answer' : session.questData.correctAnswer);
          session.finishQuest();
        }
        expect(session.hasNothingToAsk(), isTrue);
      }

      test('an association learned in both directions counts once, however often it was asked', () {
        var session = newTraining(DirectionMode.mixed);
        answerUntilDone(session);

        var result = session.createResult();
        expect(session.getLearnedThisSession(false), 4);
        expect(session.getLearnedThisSession(true), 4);
        expect(result.associationsLearned, 4);
        expect(result.associationsTotal, 4);
      });

      test('an association learned in one direction only counts once as well', () {
        var session = newTraining(DirectionMode.mixed);
        session.skipAssociation(session.questData.correctAnswer);

        var result = session.createResult();
        expect(result.associationsLearned, 1);
        expect(result.associationsTotal, 1);
      });

      test('an association answered wrong before it is learned is not counted twice in the total', () {
        var session = newTraining(DirectionMode.forwards);
        answerUntilDone(session, wrongAnswers: 2);

        var result = session.createResult();
        expect(session.wrongAnswered, isNotEmpty);
        expect(session.wrongAssociationsThisSession, isEmpty); // all answered correctly since: forgotten
        expect(result.associationsLearned, 4);
        expect(result.associationsTotal, 4);
      });

      test('an association asked but not learned yet is part of the total only', () {
        var session = newTraining(DirectionMode.mixed);
        session.storeAnswer(session.questData.correctAnswer); // three correct answers in a row are needed

        var result = session.createResult();
        expect(result.associationsLearned, 0);
        expect(result.associationsTotal, 1);
      });
    });

    group('games and the learned state', () {
      KnowledgeField twoWayField(String id) {
        var field = KnowledgeField('Area', 'Key', 'Value', KnowledgeFieldType.twoWay.name, 'What is <X>?', 'What is <X>?', id: id);
        for (var i = 0; i < 4; i++) {
          field.addKeyValuePair('key $i', 'answer $i');
        }
        return field;
      }

      AssociationsLearned learnedEverything(KnowledgeField field) {
        var learned = AssociationsLearned();
        learned.forwardsLearned[field.id] = field.keyValuePairs.keys.toList();
        learned.backwardsLearned[field.id] = field.keyValuePairs.keys.toList();
        return learned;
      }

      void useRuntime(List<KnowledgeField> fields, AssociationsLearned learned) {
        appRuntimeData = AssTraRuntimeData(false, AssTraConfig.fromString(""), AppLastValueSetting.fromString(""), fields, {},
            EndlessQuizProperties.fromString(""), learned);
      }

      for (var playingMode in [PlayingMode.match, PlayingMode.race]) {
        test('a ${playingMode.name} neither changes nor duplicates the learned state', () {
          var field = twoWayField(keyValueId);
          var learned = learnedEverything(field);
          useRuntime([field], learned);
          var session = newSession(knowledgeFields: [field], execConfig: gameConfig(DirectionMode.mixed, playingMode, 1000));
          session.beginQuestIfNeeded();
          for (var i = 0; i < 40; i++) {
            session.storeAnswer(session.questData.correctAnswer);
            session.finishQuest();
          }

          expect(learned.forwardsLearned[field.id], hasLength(4));
          expect(learned.backwardsLearned[field.id], hasLength(4));
          expect(session.createResult().associationsLearned, 0);
        });
      }

      test('a match learns nothing from correct answers', () {
        var field = twoWayField(keyValueId);
        var learned = AssociationsLearned();
        useRuntime([field], learned);
        var session = newSession(knowledgeFields: [field], execConfig: const MatchConfig(DirectionMode.mixed, 1000));
        session.beginQuestIfNeeded();
        for (var i = 0; i < 4; i++) {
          session.storeAnswer(session.questData.correctAnswer);
          session.finishQuest();
        }

        expect(learned.forwardsLearned, isEmpty);
        expect(learned.backwardsLearned, isEmpty);
      });

      test('the endless quiz asks backwards whichever knowledge field comes first, never in a one way field', () {
        var oneWay = KnowledgeField('Area', 'Key', 'Value', KnowledgeFieldType.oneWay.name, 'What is <X>?', 'What is <X>?', id: 'fOneWay');
        for (var i = 0; i < 4; i++) {
          oneWay.addKeyValuePair('key $i', 'answer $i');
        }
        var twoWay = twoWayField('fTwoWay');
        for (var fields in [[oneWay, twoWay], [twoWay, oneWay]]) {
          useRuntime(fields, AssociationsLearned());
          var session = newSession(knowledgeFields: fields, execConfig: const EndlessQuizConfig(DirectionMode.mixed));
          var backwardsInTwoWay = 0;
          for (var i = 0; i < 400; i++) {
            var quest = session.getNextQuestData();
            if (quest.knowledgeFieldId == oneWay.id) expect(quest.directionReversed, isFalse);
            if (quest.knowledgeFieldId == twoWay.id && quest.directionReversed) backwardsInTwoWay++;
          }
          expect(backwardsInTwoWay, inInclusiveRange(50, 150));
        }
      });

      test('the direction in a game does not depend on the learned state', () {
        var field = twoWayField(keyValueId);
        useRuntime([field], learnedEverything(field));
        var session = newSession(knowledgeFields: [field], execConfig: const EndlessQuizConfig(DirectionMode.mixed));
        var backwards = 0;
        for (var i = 0; i < 400; i++) {
          if (session.getNextQuestData().directionReversed) backwards++;
        }

        expect(backwards, inInclusiveRange(120, 280));
      });
    });

    test('a new quest which is not shown yet is not subtracted when the time is up', () {
      var session = newRace(5);
      session.beginQuestIfNeeded();
      session.storeAnswer(session.questData.correctAnswer);
      session.finishQuest(); // the next quest is drawn, the view counts it when it is built
      session.tickCountdown();
      session.tickCountdown();
      session.tickCountdown();
      session.tickCountdown();
      session.tickCountdown();

      expect(session.questsDone, 1);
    });
  });
}
