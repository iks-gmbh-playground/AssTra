import 'dart:io';

import 'package:asstra/1.library.train.and.play/texts/text.execution.dart';
import 'package:asstra/1.library.train.and.play/view.3execution.dart';
import 'package:asstra/1.library.train.and.play/do.train_and_play.dart';
import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

late Directory hiveDir;

void main() {
  setUpAll(() {
    // wrong answers are persisted as recent errors
    hiveDir = Directory.systemTemp.createTempSync('asstra_execution_test');
    Hive.init(hiveDir.path);
  });

  tearDownAll(() {
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  KnowledgeField fieldWithAnswers(List<String> answers, String template, {String type = 'oneWay'}) {
    var field = KnowledgeField('Area', 'Key', 'Value', type, template, template);
    for (var i = 0; i < answers.length; i++) {
      field.addKeyValuePair('key $i', answers[i]);
    }
    return field;
  }

  Future<AssTraExecutionView> pumpExecution(WidgetTester tester, List<String> answers, {double textScale = 1.0, double width = 400, String template = 'What is <X>?', bool learning = false, int numberOfAnswersInQuest = 4,
                                            DirectionMode direction = DirectionMode.forwards}) async {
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
        AssociationsLearned.fromString(""));
    var view = AssTraExecutionView(
        knowledgeFields: [field],
        execConfig: learning ? LearningConfig(direction, TrainingMode.muchKnowledge)
                             : TrainingConfig(direction, TrainingMode.muchKnowledge));
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(textScale)), child: view)));
    await tester.pump();
    return view;
  }

  final longAnswers = List.generate(4, (i) =>
      'This is a very long answer number $i that goes on and on and on, '
      'so that it cannot be shown in three lines of the answer button at all, not even close');

  /// All truncated answer texts must really show their suffix, i.e. the rendered paragraph must not exceed the line limit.
  void expectTruncatedTextsFullyVisible(WidgetTester tester) {
    final finder = find.textContaining(kTruncSuffix, findRichText: true);
    expect(finder, findsWidgets);
    for (final element in finder.evaluate()) {
      final paragraph = element.renderObject as RenderParagraph;
      expect(paragraph.didExceedMaxLines, isFalse, reason: 'suffix is cut off');
      expect(paragraph.size.height, lessThanOrEqualTo(kMaxAnswerLines * kAnswerFontSize * 1.6));
    }
  }

  for (var scale in [1.0, 1.3, 2.0]) {
    for (var width in [320.0, 400.0]) {
      testWidgets('long answers: no overflow, suffix visible (scale $scale, width $width)', (tester) async {
        await pumpExecution(tester, longAnswers, textScale: scale, width: width);
        expect(tester.takeException(), isNull);
        expectTruncatedTextsFullyVisible(tester);
      });
    }
  }

  testWidgets('one very long word without spaces', (tester) async {
    await pumpExecution(tester, List.generate(4, (i) => '${'x' * 300}$i')); // answers must differ, or the quest generator never ends
    expect(tester.takeException(), isNull);
    expectTruncatedTextsFullyVisible(tester);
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
      expect(find.widgetWithText(ElevatedButton, textExecutionStop), findsOneWidget);
      // Skip and Tell sit in the vertical middle of the screen (height 800)
      expect(tester.getCenter(skipButton).dy, inInclusiveRange(350, 450));
      expect(tester.getCenter(tellButton).dy, inInclusiveRange(350, 450));
    });

    testWidgets('Tell hides Skip and Tell, shows the answer, Correct and Wrong', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true);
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

    testWidgets('a long answer is cut and a tap on it shows the full text', (tester) async {
      await pumpExecution(tester, longAnswers, learning: true);
      await tester.tap(tellButton);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expectTruncatedTextsFullyVisible(tester);
      await tester.tap(find.textContaining(kTruncSuffix, findRichText: true));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });

  testWidgets('a game with several knowledge fields with different keys asks quests of all of them', (tester) async {
    await pumpExecution(tester, List.generate(4, (i) => 'answer $i'));
    var second = KnowledgeField('Area', 'Other', 'Thing', KnowledgeFieldType.oneWay.name, '', '');
    for (var i = 0; i < 4; i++) {
      second.addKeyValuePair('other $i', 'thing $i');
    }
    appRuntimeData.knowledgeFields.add(second);
    var view = AssTraExecutionView(knowledgeFields: appRuntimeData.knowledgeFields,
                                   execConfig: PlayingConfig(DirectionMode.forwards, PlayingMode.match, 100));
    await tester.pumpWidget(MaterialApp(home: view));
    await tester.pump();

    var askedFields = <String>{};
    for (var i = 0; i < 20; i++) {
      askedFields.add(view.questData.knowledgeFieldName);
      await tester.tap(find.text(view.questData.correctAnswer));
      await tester.pump(const Duration(seconds: 10));
      expect(tester.takeException(), isNull);
    }
    expect(askedFields, {'Key - Value', 'Other - Thing'});
  });

  group('wrong associations', () {
    final shortAnswers = List.generate(4, (i) => 'answer $i');

    Future<void> rateWrong(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionTellButton));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textExecutionWrongButton));
      await tester.pump();
    }

    testWidgets('a wrong answer is collected for the session and as recent error', (tester) async {
      var view = await pumpExecution(tester, shortAnswers);
      var quest = view.questData;
      var wrongAnswer = quest.possibleAnswers.firstWhere((answer) => answer != quest.correctAnswer);
      await tester.tap(find.text(wrongAnswer));
      await tester.pump(const Duration(seconds: 10)); // the result is shown for a moment

      expect(view.wrongAssociationsThisSession, hasLength(1));
      expect(view.wrongAssociationsThisSession.single.knowledgeFieldName, 'Key - Value');
      expect(view.wrongAssociationsThisSession.single.key, quest.questKey);
      expect(view.wrongAssociationsThisSession.single.value, quest.correctAnswer);
      expect(appRuntimeData.recentErrors['Key - Value'], [quest.questKey]);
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
      expect(appRuntimeData.recentErrors['Key - Value']!.toSet(), askedKeys);
      expect(appRuntimeData.recentErrors['Key - Value'], hasLength(askedKeys.length));
    });

    testWidgets('a wrong answer in backwards direction is collected in forward orientation', (tester) async {
      var view = await pumpExecution(tester, shortAnswers, learning: true, direction: DirectionMode.backwards);
      var quest = view.questData;
      expect(quest.directionReversed, isTrue);
      await rateWrong(tester);

      expect(view.wrongAssociationsThisSession.single.key, quest.correctAnswer);
      expect(view.wrongAssociationsThisSession.single.value, quest.questKey);
      expect(view.wrongAssociationsThisSession.single.key, startsWith('key '));
    });

    testWidgets('recent errors mode asks the recent errors only, answers come from the complete field', (tester) async {
      await pumpExecution(tester, List.generate(12, (i) => 'answer $i'), learning: false);
      var original = appRuntimeData.knowledgeFields.single;
      appRuntimeData.recentErrors = {original.getName(): ['key 3', 'key 7']};
      var view = AssTraExecutionView(knowledgeFields: [appRuntimeData.createRecentErrorsField(original.getName())],
                                     execConfig: TrainingConfig(DirectionMode.forwards, TrainingMode.muchKnowledge),
                                     recentErrorsMode: true);
      await tester.pumpWidget(MaterialApp(home: view));
      await tester.pump();

      expect(['key 3', 'key 7'], contains(view.questData.questKey));
      expect(view.questData.possibleAnswers, hasLength(4)); // the reduced field alone has two values only
    });

    testWidgets('recent errors mode shows wrong answers in the session, but leaves the recent errors unchanged', (tester) async {
      await pumpExecution(tester, List.generate(12, (i) => 'answer $i'));
      var original = appRuntimeData.knowledgeFields.single;
      appRuntimeData.recentErrors = {original.getName(): ['key 3', 'key 7']};
      var view = AssTraExecutionView(knowledgeFields: [appRuntimeData.createRecentErrorsField(original.getName())],
                                     execConfig: LearningConfig(DirectionMode.forwards, TrainingMode.muchKnowledge),
                                     recentErrorsMode: true);
      await tester.pumpWidget(MaterialApp(home: view));
      await tester.pump();

      var askedKey = view.questData.questKey;
      await rateWrong(tester);

      expect(view.wrongAssociationsThisSession.single.key, askedKey);
      expect(appRuntimeData.recentErrors, {original.getName(): ['key 3', 'key 7']});
    });
  });
}
