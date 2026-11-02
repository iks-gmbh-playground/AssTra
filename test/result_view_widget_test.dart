import 'dart:io';

import 'package:asstra/1.library.train.and.play/do.execution.dart';
import 'package:asstra/1.library.train.and.play/do.train_and_play.dart';
import 'package:asstra/1.library.train.and.play/texts/text.errors.dart';
import 'package:asstra/1.library.train.and.play/texts/text.resultview.dart';
import 'package:asstra/1.library.train.and.play/view.4results.dart';
import 'package:asstra/1.library.train.and.play/view.5errors.dart';
import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/4.view.hall.of.fame/do.halloffame.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/app.runtime.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

late Directory hiveDir;

void main() {
  // a game of any kind: the kind of the configuration follows the mode
  PlayingConfig gameConfig(DirectionMode direction, PlayingMode mode, int duration) => switch (mode) {
    PlayingMode.match => MatchConfig(direction, duration),
    PlayingMode.race => RaceConfig(direction, duration),
    PlayingMode.endlessQuiz => EndlessQuizConfig(direction),
  };

  setUpAll(() {
    // removing recent errors is persisted
    hiveDir = Directory.systemTemp.createTempSync('asstra_result_test');
    Hive.init(hiveDir.path);
  });

  tearDownAll(() {
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  // the id of the knowledge field, other than its name 'Key - Value'
  const fieldId = 'fKeyValue';
  late KnowledgeField field;

  setUp(() {
    field = KnowledgeField('Area', 'Key', 'Value', KnowledgeFieldType.oneWay.name, '', '', id: fieldId);
    for (var i = 0; i < 6; i++) {
      field.addKeyValuePair('key $i', 'value $i');
    }
    appRuntimeData = AssTraRuntimeData(false,
        AssTraConfig.fromString(""),
        AppLastValueSetting.fromString(""),
        [field],
        {},
        EndlessQuizProperties.fromString(""),
        AssociationsLearned());
  });

  final wrongAssociations = List.generate(3, (i) => WrongAssociation(fieldId, 'key $i', 'value $i'));

  /// recent errors of the given keys in one direction
  List<RecentErrorId> errorsOf(List<String> keys, {bool reversed = false}) => [for (var key in keys) (key: key, reversed: reversed)];

  Future<void> pumpResult(WidgetTester tester, {List<WrongAssociation> wrong = const [], List<WrongAssociation> removable = const [], bool recentErrorsMode = false, int questsDone = 5}) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var result = ExecResult(const TrainingConfig(DirectionMode.forwards, TrainingMode.muchKnowledge), [field],
                            1000, questsDone, questsDone - wrong.length, 6, 0,
                            wrongAssociations: wrong, recentErrorsMode: recentErrorsMode, removableRecentErrors: removable);
    await tester.pumpWidget(MaterialApp(home: AssTraExecResultView(execResult: result)));
  }

  final showErrorsButton = find.widgetWithText(ElevatedButton, textResultviewShowErrorsButton);
  final removeButton = find.widgetWithText(ElevatedButton, textResultviewRemoveButton);

  group('show errors', () {
    testWidgets('button is hidden without wrong answers', (tester) async {
      await pumpResult(tester);
      expect(showErrorsButton.hitTestable(), findsNothing);
    });

    testWidgets('button opens the table of wrong associations', (tester) async {
      await pumpResult(tester, wrong: wrongAssociations);
      expect(showErrorsButton.hitTestable(), findsOneWidget);
      var text = tester.widget<Text>(find.descendant(of: showErrorsButton, matching: find.text(textResultviewShowErrorsButton)));
      expect(text.style?.fontWeight, FontWeight.normal);
      await tester.tap(showErrorsButton);
      await tester.pumpAndSettle();

      expect(find.byType(AssTraErrorListView), findsOneWidget);
      expect(find.text('$textErrorsSubtitle (${wrongAssociations.length})'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, textErrorsOkButton), findsNothing); // nothing to confirm
      expect(find.widgetWithText(ElevatedButton, textErrorsBackButton), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, textErrorsCancelButton), findsNothing);
      // the keys are not bold
      expect(tester.widget<Text>(find.text(wrongAssociations.first.key)).style?.fontWeight, isNot(FontWeight.bold));
      expect(find.text(textErrorsColumnKey), findsOneWidget);
      expect(find.text(textErrorsColumnValue), findsOneWidget);
      for (var association in wrongAssociations) {
        expect(find.text(association.key), findsOneWidget);
        expect(find.text(association.value), findsOneWidget);
      }
    });

    testWidgets('an arrow shows the direction an association was answered wrong in', (tester) async {
      await pumpResult(tester, wrong: [WrongAssociation(fieldId, 'key 0', 'value 0'),
                                       WrongAssociation(fieldId, 'key 1', 'value 1', reversed: true)]);
      await tester.tap(showErrorsButton);
      await tester.pumpAndSettle();

      Finder arrowInRowOf(String key, String arrow) => find.descendant(
          of: find.ancestor(of: find.text(key), matching: find.byType(Row)).first, matching: find.text(arrow));
      expect(arrowInRowOf('key 0', textErrorsDirectionForwards), findsOneWidget);
      expect(arrowInRowOf('key 0', textErrorsDirectionBackwards), findsNothing);
      expect(arrowInRowOf('key 1', textErrorsDirectionBackwards), findsOneWidget);
      expect(arrowInRowOf('key 1', textErrorsDirectionForwards), findsNothing);
    });

    testWidgets('a tap on a line opens the dialog, < and > browse, Back closes', (tester) async {
      await pumpResult(tester, wrong: wrongAssociations);
      await tester.tap(showErrorsButton);
      await tester.pumpAndSettle();

      final dialog = find.byType(AlertDialog);
      final previous = find.widgetWithText(ElevatedButton, '<');
      final next = find.widgetWithText(ElevatedButton, '>');
      bool isEnabled(Finder button) => tester.widget<ElevatedButton>(button).onPressed != null;
      void expectShown(int index) {
        expect(find.descendant(of: dialog, matching: find.text('key $index')), findsOneWidget);
        expect(find.descendant(of: dialog, matching: find.text('value $index')), findsOneWidget);
      }

      await tester.tap(find.text('key 1'));
      await tester.pumpAndSettle();
      expectShown(1);
      expect(isEnabled(previous), isTrue);
      expect(isEnabled(next), isTrue);

      await tester.tap(previous);
      await tester.pump();
      expectShown(0);
      expect(isEnabled(previous), isFalse);
      expect(isEnabled(next), isTrue);

      await tester.tap(next);
      await tester.pump();
      await tester.tap(next);
      await tester.pump();
      expectShown(2);
      expect(isEnabled(previous), isTrue);
      expect(isEnabled(next), isFalse);

      await tester.tap(find.descendant(of: dialog, matching: find.widgetWithText(ElevatedButton, 'Back')));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(find.byType(AssTraErrorListView), findsOneWidget);
    });
  });

  group('remove old errors', () {
    final removable = [WrongAssociation(fieldId, 'key 1', 'value 1'), WrongAssociation(fieldId, 'key 3', 'value 3')];
    final page = find.byType(AssTraErrorListView);
    final okButton = find.widgetWithText(ElevatedButton, textErrorsOkButton);

    testWidgets('is offered after a recent errors execution with finally correct answered associations only', (tester) async {
      await pumpResult(tester, recentErrorsMode: true, removable: removable);
      expect(removeButton.hitTestable(), findsOneWidget);

      // wrong answers before do not matter
      await pumpResult(tester, recentErrorsMode: true, wrong: wrongAssociations, removable: removable);
      expect(removeButton.hitTestable(), findsOneWidget);

      await pumpResult(tester, recentErrorsMode: true, wrong: wrongAssociations);
      expect(removeButton.hitTestable(), findsNothing);

      await pumpResult(tester, removable: removable);
      expect(removeButton.hitTestable(), findsNothing);
    });

    testWidgets('has no info icon and a text which is not bold', (tester) async {
      await pumpResult(tester, recentErrorsMode: true);
      var infoIconsWithoutButton = find.byIcon(infoIcon).evaluate().length;
      await pumpResult(tester, recentErrorsMode: true, removable: removable);
      expect(find.byIcon(infoIcon), findsNWidgets(infoIconsWithoutButton));
      var text = tester.widget<Text>(find.descendant(of: removeButton, matching: find.text(textResultviewRemoveButton)));
      expect(text.style?.fontWeight, FontWeight.normal);
    });

    testWidgets('lists the associations to be removed on the error page, Back keeps them', (tester) async {
      appRuntimeData.recentErrors = {fieldId: errorsOf(['key 0', 'key 1', 'key 3'])};
      await pumpResult(tester, recentErrorsMode: true, removable: removable);
      await tester.tap(removeButton);
      await tester.pumpAndSettle();

      expect(page, findsOneWidget);
      expect(find.text(textErrorsRemoveSubtitle), findsOneWidget);
      expect(tester.widget<ElevatedButton>(okButton).style?.backgroundColor?.resolve({}), Colors.green.shade700);
      expect(find.text('key 1'), findsOneWidget);
      expect(find.text('value 3'), findsOneWidget);
      expect(find.text('key 0'), findsNothing);

      expect(find.widgetWithText(ElevatedButton, textErrorsOkButton), findsOneWidget);
      expect(textErrorsOkButton, 'OK, remove!');
      expect(find.widgetWithText(ElevatedButton, textErrorsBackButton), findsNothing);
      await tester.tap(find.widgetWithText(ElevatedButton, textErrorsCancelButton));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(appRuntimeData.recentErrors, {fieldId: errorsOf(['key 0', 'key 1', 'key 3'])});
      expect(find.byType(AssTraExecResultView), findsOneWidget);
    });

    testWidgets('OK removes the listed associations only', (tester) async {
      appRuntimeData.recentErrors = {fieldId: errorsOf(['key 0', 'key 1', 'key 3']), 'fOtherField': errorsOf(['x'])};
      await pumpResult(tester, recentErrorsMode: true, removable: removable);
      await tester.tap(removeButton);
      await tester.pumpAndSettle();
      await tester.tap(okButton);
      await tester.pump();
      expect(appRuntimeData.recentErrors, {fieldId: errorsOf(['key 0']), 'fOtherField': errorsOf(['x'])});
    });

    testWidgets('OK removes the error of the listed direction only', (tester) async {
      appRuntimeData.recentErrors = {fieldId: [...errorsOf(['key 1', 'key 3']), ...errorsOf(['key 1'], reversed: true)]};
      await pumpResult(tester, recentErrorsMode: true, removable: removable);
      await tester.tap(removeButton);
      await tester.pumpAndSettle();
      await tester.tap(okButton);
      await tester.pump();
      expect(appRuntimeData.recentErrors, {fieldId: errorsOf(['key 1'], reversed: true)});
    });

    testWidgets('a knowledge field without recent errors left is dropped', (tester) async {
      appRuntimeData.recentErrors = {fieldId: errorsOf(['key 1', 'key 3']), 'fOtherField': errorsOf(['x'])};
      await pumpResult(tester, recentErrorsMode: true, removable: removable);
      await tester.tap(removeButton);
      await tester.pumpAndSettle();
      await tester.tap(okButton);
      await tester.pump();
      expect(appRuntimeData.recentErrors.keys, ['fOtherField']);
    });
  });

  group('done with training', () {
    KnowledgeField twoWayField() {
      var twoWay = KnowledgeField('Area', 'Key', 'Value', KnowledgeFieldType.twoWay.name, 'What is <>?', 'Which is <>?', id: fieldId);
      for (var i = 0; i < 6; i++) {
        twoWay.addKeyValuePair('key $i', 'value $i');
      }
      return twoWay;
    }

    Future<void> pumpTrainingResult(WidgetTester tester, KnowledgeField trained, DirectionMode direction) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      appRuntimeData.knowledgeFields..clear()..add(trained);
      var result = ExecResult(TrainingConfig(direction, TrainingMode.muchKnowledge), [trained], 1000, 1, 1, 1, 0);
      await tester.pumpWidget(MaterialApp(home: AssTraExecResultView(execResult: result)));
    }

    final doneTitle = find.textContaining(textResultviewSubtitleLine2, findRichText: true);

    /// what the training itself finds to ask: the result page must agree with it
    bool trainingHasNothingToAsk(KnowledgeField trained, DirectionMode direction) =>
        ExecutionSession(appRuntimeData, knowledgeFields: [trained], execConfig: TrainingConfig(direction, TrainingMode.muchKnowledge))
            .hasNothingToAsk();

    testWidgets('mixed: all learned forwards only is not done, the training has backwards left to ask', (tester) async {
      var trained = twoWayField();
      appRuntimeData.associationsLearned.forwardsLearned[fieldId] = trained.keyValuePairs.keys.toList();

      await pumpTrainingResult(tester, trained, DirectionMode.mixed);

      expect(doneTitle, findsNothing);
      expect(trainingHasNothingToAsk(trained, DirectionMode.mixed), isFalse); // the training would go on
    });

    testWidgets('mixed: an association learned in one direction each is not done either', (tester) async {
      var trained = twoWayField();
      var keys = trained.keyValuePairs.keys.toList();
      appRuntimeData.associationsLearned.forwardsLearned[fieldId] = keys.sublist(0, 3);
      appRuntimeData.associationsLearned.backwardsLearned[fieldId] = keys.sublist(3);

      await pumpTrainingResult(tester, trained, DirectionMode.mixed);

      expect(doneTitle, findsNothing);
    });

    testWidgets('mixed: done when both directions are learned', (tester) async {
      var trained = twoWayField();
      appRuntimeData.associationsLearned.forwardsLearned[fieldId] = trained.keyValuePairs.keys.toList();
      appRuntimeData.associationsLearned.backwardsLearned[fieldId] = trained.keyValuePairs.keys.toList();

      await pumpTrainingResult(tester, trained, DirectionMode.mixed);

      expect(doneTitle, findsOneWidget);
      expect(trainingHasNothingToAsk(trained, DirectionMode.mixed), isTrue);
    });

    testWidgets('forwards and backwards look at their own direction only', (tester) async {
      var trained = twoWayField();
      appRuntimeData.associationsLearned.forwardsLearned[fieldId] = trained.keyValuePairs.keys.toList();

      await pumpTrainingResult(tester, trained, DirectionMode.forwards);
      expect(doneTitle, findsOneWidget);

      await pumpTrainingResult(tester, trained, DirectionMode.backwards);
      expect(doneTitle, findsNothing);
    });

    testWidgets('a one way field is done when it is learned forwards, whatever direction was chosen', (tester) async {
      appRuntimeData.associationsLearned.forwardsLearned[fieldId] = field.keyValuePairs.keys.toList();

      await pumpTrainingResult(tester, field, DirectionMode.mixed);

      expect(doneTitle, findsOneWidget);
    });
  });

  group('qualification for the hall of fame', () {
    // the list holds up to 10 entries; the entries of the list are 5 quests, all correct, in 1 second
    List<HallOfFameEntry> entries(int count, {int millisNeeded = 1000}) =>
        [for (var i = 0; i < count; i++) HallOfFameEntry(5, 'P$i', 't$i', millisNeeded, 'Forwards', 5)];

    bool qualifies({required List<HallOfFameEntry> list, int millisNeeded = 2000, int questsOk = 5, int questsDone = 5, PlayingMode mode = PlayingMode.match}) {
      appRuntimeData.appHallOfFameData[fieldId] = list;
      var result = ExecResult(gameConfig(DirectionMode.forwards, mode, 5), [field], millisNeeded, questsDone, questsOk, 6, 0);
      return AssTraExecResultView(execResult: result).isNewHighscore();
    }

    test('an empty list takes every result', () {
      expect(qualifies(list: []), isTrue);
    });

    test('place 10 is open as long as there are 9 entries, even if the result is the worst', () {
      expect(qualifies(list: entries(9)), isTrue);
    });

    test('a full list does not take a result worse than all its entries', () {
      expect(qualifies(list: entries(10)), isFalse);
    });

    test('a full list takes a result better than its worst entry', () {
      expect(qualifies(list: entries(10), millisNeeded: 500), isTrue);
    });

    test('place 10 of a list of 10 qualifies, place 11 does not', () {
      var nine = entries(9, millisNeeded: 1000);
      var tenth = [...nine, HallOfFameEntry(5, 'last', 't', 3000, 'Forwards', 5)];
      expect(qualifies(list: tenth, millisNeeded: 2000), isTrue); // better than the last one: place 10
      expect(qualifies(list: tenth, millisNeeded: 4000), isFalse); // worse than the last one: place 11
    });

    test('the number of places follows the configuration', () {
      appRuntimeData.appConfigData.addProperty('numberOfEntriesInHighscoreList', '3');
      expect(qualifies(list: entries(2)), isTrue);
      expect(qualifies(list: entries(3)), isFalse);
    });

    test('results with too many errors never qualify', () {
      expect(qualifies(list: [], questsOk: 1, questsDone: 5), isFalse);
    });

    test('training does not qualify', () {
      appRuntimeData.appHallOfFameData[fieldId] = [];
      var result = ExecResult(const TrainingConfig(DirectionMode.forwards, TrainingMode.muchKnowledge), [field], 1000, 5, 5, 6, 0);
      expect(AssTraExecResultView(execResult: result).isNewHighscore(), isFalse);
    });
  });
}
