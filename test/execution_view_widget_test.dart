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

void main() {

  KnowledgeField fieldWithAnswers(List<String> answers, String template) {
    var field = KnowledgeField('Area', 'Key', 'Value', KnowledgeFieldType.oneWay.name, template, template);
    for (var i = 0; i < answers.length; i++) {
      field.addKeyValuePair('key $i', answers[i]);
    }
    return field;
  }

  Future<void> pumpExecution(WidgetTester tester, List<String> answers, {double textScale = 1.0, double width = 400, String template = 'What is <X>?'}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var field = fieldWithAnswers(answers, template);
    appRuntimeData = AssTraRuntimeData(false,
        AssTraConfig.fromString("numberOfAnswersInQuest=4"),
        AppLastValueSetting.fromString(""),
        [field],
        {},
        EndlessQuizProperties.fromString(""),
        AssociationsLearned.fromString(""));
    var view = AssTraExecutionView(
        knowledgeFields: [field],
        execConfig: TrainingConfig(DirectionMode.forwards, TrainingMode.muchKnowledge));
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(textScale)), child: view)));
    await tester.pump();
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

  final longTemplate = '${List.generate(40, (i) => 'word$i').join(' ')} <X>?';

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
}
