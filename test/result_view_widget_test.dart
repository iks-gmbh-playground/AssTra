import 'dart:io';

import 'package:asstra/1.library.train.and.play/do.train_and_play.dart';
import 'package:asstra/1.library.train.and.play/texts/text.errors.dart';
import 'package:asstra/1.library.train.and.play/texts/text.resultview.dart';
import 'package:asstra/1.library.train.and.play/view.4results.dart';
import 'package:asstra/1.library.train.and.play/view.5errors.dart';
import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

late Directory hiveDir;

void main() {
  setUpAll(() {
    // removing recent errors is persisted
    hiveDir = Directory.systemTemp.createTempSync('asstra_result_test');
    Hive.init(hiveDir.path);
  });

  tearDownAll(() {
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  late KnowledgeField field;

  setUp(() {
    field = KnowledgeField('Area', 'Key', 'Value', KnowledgeFieldType.oneWay.name, '', '');
    for (var i = 0; i < 6; i++) {
      field.addKeyValuePair('key $i', 'value $i');
    }
    appRuntimeData = AssTraRuntimeData(false,
        AssTraConfig.fromString(""),
        AppLastValueSetting.fromString(""),
        [field],
        {},
        EndlessQuizProperties.fromString(""),
        AssociationsLearned.fromString(""));
  });

  final wrongAssociations = List.generate(3, (i) => WrongAssociation('Key - Value', 'key $i', 'value $i'));

  Future<void> pumpResult(WidgetTester tester, {List<WrongAssociation> wrong = const [], bool recentErrorsMode = false, int questsDone = 5}) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var result = ExecResult(TrainingConfig(DirectionMode.forwards, TrainingMode.muchKnowledge), [field],
                            1000, questsDone, questsDone - wrong.length, 6, 0,
                            wrongAssociations: wrong, recentErrorsMode: recentErrorsMode);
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
      await tester.tap(showErrorsButton);
      await tester.pumpAndSettle();

      expect(find.byType(AssTraErrorListView), findsOneWidget);
      expect(find.text(textErrorsColumnKey), findsOneWidget);
      expect(find.text(textErrorsColumnValue), findsOneWidget);
      for (var association in wrongAssociations) {
        expect(find.text(association.key), findsOneWidget);
        expect(find.text(association.value), findsOneWidget);
      }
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

  group('remove', () {
    testWidgets('is offered after a recent errors execution without wrong answers only', (tester) async {
      await pumpResult(tester, recentErrorsMode: true);
      expect(removeButton.hitTestable(), findsOneWidget);
      expect(showErrorsButton.hitTestable(), findsNothing);

      await pumpResult(tester, recentErrorsMode: true, wrong: wrongAssociations);
      expect(removeButton.hitTestable(), findsNothing);

      await pumpResult(tester, recentErrorsMode: true, questsDone: 0);
      expect(removeButton.hitTestable(), findsNothing);

      await pumpResult(tester);
      expect(removeButton.hitTestable(), findsNothing);
    });

    testWidgets('info icon explains which recent errors are removed', (tester) async {
      await pumpResult(tester, recentErrorsMode: true);
      final infoButton = find.descendant(of: find.ancestor(of: removeButton, matching: find.byType(Row)), matching: find.byIcon(infoIcon));
      await tester.tap(infoButton.first);
      await tester.pumpAndSettle();
      expect(find.textContaining(textResultviewRemoveInfoTitle), findsOneWidget);
      expect(find.textContaining('Key - Value', findRichText: true), findsOneWidget);
    });

    testWidgets('removes the recent errors of the played knowledge fields', (tester) async {
      appRuntimeData.recentErrors = {'Key - Value': ['key 0', 'key 1', 'key 2', 'key 3'], 'Other - Field': ['x']};
      await pumpResult(tester, recentErrorsMode: true);
      await tester.tap(removeButton);
      await tester.pumpAndSettle();
      expect(appRuntimeData.recentErrors.keys, ['Other - Field']);
      expect(find.textContaining(textResultviewRemovedText, findRichText: true), findsOneWidget);
    });
  });
}
