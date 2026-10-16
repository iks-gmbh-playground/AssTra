import 'dart:io';

import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/2.manage.knowledge.base/view.importKnowledgeField.dart';
import 'package:asstra/2.manage.knowledge.base/view.viewKnowledgeField.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/4.view.hall.of.fame/do.halloffame.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/widgets/StringInput.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/main.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

late Directory hiveDir;

void main() {
  setUpAll(() {
    // adding an association or switching the type persists the knowledge field
    hiveDir = Directory.systemTemp.createTempSync('asstra_manage_test');
    Hive.init(hiveDir.path);
    if (! Hive.isAdapterRegistered(KnowledgeFieldAdapter().typeId)) Hive.registerAdapter(KnowledgeFieldAdapter());
    if (! Hive.isAdapterRegistered(HallOfFameEntryAdapter().typeId)) Hive.registerAdapter(HallOfFameEntryAdapter());
  });

  tearDownAll(() {
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  const twoWay = 'twoWay';
  const oneWay = 'oneWay';

  /// several countries share a continent
  KnowledgeField fieldWithAmbiguousValues(String backwardQuestion) {
    return KnowledgeField.formString('Geography\nCountry # Continent\nOn which continent is <>?\n$backwardQuestion\n'
        'Brasilien # Südamerika\nPeru # Südamerika\nIsland # Europa\nChina # Asien\nJapan # Asien');
  }

  void initRuntimeData(List<KnowledgeField> knowledgeFields) {
    appRuntimeData = AssTraRuntimeData(false,
        AssTraConfig.fromString(''),
        AppLastValueSetting.fromString(''),
        knowledgeFields,
        {},
        EndlessQuizProperties.fromString(''),
        AssociationsLearned.fromString(''));
  }

  Future<void> pumpView(WidgetTester tester, Widget view) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: view));
    await tester.pump();
  }

  group('import view', () {
    Finder backwardQuestionField() => find.descendant(
        of: find.byWidgetPredicate((widget) => widget is AsstraStringInput &&widget.name == 'Backwards Question'),
        matching: find.byType(TextFormField));

    testWidgets('a field with ambiguous values and backward question is offered as two-way without any dialog', (tester) async {
      initRuntimeData([]);
      var view = AssTraImportView(fieldWithAmbiguousValues('Name a country in <>!'));
      await pumpView(tester, view);
      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(twoWay), findsOneWidget);
      expect(find.byIcon(twoWayArrow), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, textMainOkButtonText), findsOneWidget);
      expect(view.type.value, twoWay);
    });

    testWidgets('the backward question is shown also if empty, the type follows it', (tester) async {
      initRuntimeData([]);
      var view = AssTraImportView(fieldWithAmbiguousValues(''));
      await pumpView(tester, view);
      expect(backwardQuestionField(), findsOneWidget);
      expect(find.text(oneWay), findsOneWidget);

      await tester.enterText(backwardQuestionField(), 'Name a country in <>!');
      await tester.pump();
      expect(find.text(twoWay), findsOneWidget);
      expect(view.type.value, twoWay);

      await tester.enterText(backwardQuestionField(), '  ');
      await tester.pump();
      expect(find.text(oneWay), findsOneWidget);
      expect(view.type.value, oneWay);
    });

    testWidgets('the arrow icon switches the type', (tester) async {
      initRuntimeData([]);
      var view = AssTraImportView(fieldWithAmbiguousValues('Name a country in <>!'));
      await pumpView(tester, view);

      await tester.tap(find.byIcon(twoWayArrow));
      await tester.pump();
      expect(find.text(oneWay), findsOneWidget);
      expect(find.byIcon(oneWayArrow), findsOneWidget);
      expect(view.type.value, oneWay);

      await tester.tap(find.byIcon(oneWayArrow));
      await tester.pump();
      expect(find.text(twoWay), findsOneWidget);
      expect(view.type.value, twoWay);
    });
  });

  group('knowledge field view', () {
    testWidgets('the type button switches the type of the knowledge field', (tester) async {
      var field = fieldWithAmbiguousValues('');
      initRuntimeData([field]);
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));
      expect(find.text(oneWay), findsOneWidget);

      await tester.tap(find.text(oneWay));
      await tester.pump();
      expect(field.type, twoWay);
      expect(find.text(twoWay), findsOneWidget);
      expect(find.byIcon(twoWayArrow), findsOneWidget);
      expect(appRuntimeData.knowledgeFields, hasLength(1)); // persisted, but not added a second time

      await tester.tap(find.text(twoWay));
      await tester.pump();
      expect(field.type, oneWay);
    });

    testWidgets('a two-way field accepts a value that already exists', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      expect(field.type, twoWay);
      initRuntimeData([field]);
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.byIcon(addIcon));
      await tester.pump();
      await tester.enterText(find.byType(TextFormField).at(0), 'Chile');
      await tester.enterText(find.byType(TextFormField).at(1), 'Südamerika');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textMainOkButtonText));
      await tester.pump();

      expect(find.byType(AlertDialog), findsNothing);
      expect(field.keyValuePairs['Chile'], 'Südamerika');
      expect(field.keyValuePairs.keys.where((key) => field.keyValuePairs[key] == 'Südamerika'), hasLength(3));
      expect(appRuntimeData.knowledgeFields, hasLength(1)); // persisted, but not added a second time
    });

    testWidgets('deleting an association keeps the knowledge field once, also if nothing is learned yet', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.enterText(find.byType(TextFormField).first, 'Japan'); // China still has the value Asien
      await tester.pump();
      await tester.tap(find.byIcon(deleteIcon));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes, do it!'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(field.keyValuePairs.containsKey('Japan'), isFalse);
      expect(field.keyValuePairs, hasLength(4));
      expect(appRuntimeData.knowledgeFields, hasLength(1)); // persisted, but not added a second time
    });
  });
}
