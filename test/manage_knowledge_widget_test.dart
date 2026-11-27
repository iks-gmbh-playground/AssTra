import 'dart:async';
import 'dart:io';

import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/2.manage.knowledge.base/text.manage.knowledge.base.dart';
import 'package:asstra/2.manage.knowledge.base/view.importKnowledgeField.dart';
import 'package:asstra/2.manage.knowledge.base/view.manage.overview.dart';
import 'package:asstra/2.manage.knowledge.base/view.viewKnowledgeField.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/4.view.hall.of.fame/do.halloffame.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/widgets/app_main_page.dart';
import 'package:asstra/common/widgets/string_input.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/app.runtime.dart';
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
        AssociationsLearned());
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

      await tester.enterText(backwardQuestionField(), '  ');
      await tester.pump();
      expect(find.text(oneWay), findsOneWidget);
    });

    testWidgets('the arrow icon switches the type', (tester) async {
      initRuntimeData([]);
      var view = AssTraImportView(fieldWithAmbiguousValues('Name a country in <>!'));
      await pumpView(tester, view);

      await tester.tap(find.byIcon(twoWayArrow));
      await tester.pump();
      expect(find.text(oneWay), findsOneWidget);
      expect(find.byIcon(oneWayArrow), findsOneWidget);

      await tester.tap(find.byIcon(oneWayArrow));
      await tester.pump();
      expect(find.text(twoWay), findsOneWidget);
    });

    testWidgets('a file ambiguous in both directions is rejected with an example for each direction', (tester) async {
      initRuntimeData([]);
      var field = KnowledgeField.formString('Geography\nCountry # Continent\nOn which continent is <>?\nName a country in <>!\n'
          'Brasilien # Südamerika\nPeru # Südamerika\nIsland # Europa\nChina # Asien\nChina # Antarktis\nAustralien # Ozeanien');
      await pumpView(tester, AssTraImportView(field));
      expect(tester.takeException(), isNull);
      expect(find.widgetWithText(ElevatedButton, textMainOkButtonText), findsNothing);
      expect(find.text("The file contains both ambiguous keys and ambiguous values. This kind of data is not allowed. Example:\n"
          "The key 'China' has several values: 'Asien', 'Antarktis'.\n"
          "The value 'Südamerika' has several keys: 'Brasilien', 'Peru'."), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, textImportReverseButtonText), findsNothing);
      expect(find.widgetWithText(ElevatedButton, textMainCancelButtonText), findsOneWidget);
      // area, key name and value name are shown
      expect(find.byType(AsstraStringInput), findsNWidgets(3));
      expect(find.widgetWithText(TextFormField, 'Country'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Continent'), findsOneWidget);
      expect(find.text(textTypeLabel), findsNothing);
      expect(find.text('# Associations:'), findsNothing);
    });

    testWidgets('a file with format problem shows only the error message and Cancel', (tester) async {
      initRuntimeData([]);
      var field = KnowledgeField.importFailed(textImportFormatProblem);
      await pumpView(tester, AssTraImportView(field));
      expect(tester.takeException(), isNull);
      expect(find.text(textImportFormatProblem), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, textMainCancelButtonText), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, textMainOkButtonText), findsNothing);
      expect(find.byType(AsstraStringInput), findsNothing);
      expect(find.textContaining(textImportCheckDataOf), findsNothing);
      expect(find.text('# Associations:'), findsNothing);
    });

    testWidgets('the page scrolls if the screen is too small, error messages have a margin', (tester) async {
      initRuntimeData([]);
      var field = KnowledgeField.formString('Geography\nCountry # Continent\nOn which continent is <>?\nName a country in <>!\n'
          'Brasilien # Südamerika\nPeru # Südamerika\nIsland # Europa\nChina # Asien\nChina # Antarktis\nAustralien # Ozeanien');
      tester.view.physicalSize = const Size(800, 500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: AssTraImportView(field)));
      await tester.pump();
      expect(tester.takeException(), isNull); // no overflow

      Finder cancelButton = find.widgetWithText(ElevatedButton, textMainCancelButtonText);
      expect(tester.getTopLeft(cancelButton).dy, greaterThan(500));
      await tester.scrollUntilVisible(cancelButton, 100, scrollable: find.byType(Scrollable).last);
      expect(tester.getTopLeft(cancelButton).dy, lessThan(500));

      Finder message = find.textContaining('both ambiguous keys and ambiguous values');
      expect(tester.getTopLeft(message).dx, greaterThanOrEqualTo(16));
      expect(tester.getTopRight(message).dx, lessThanOrEqualTo(800 - 16));
    });

    testWidgets('the title names the import file, not the area', (tester) async {
      initRuntimeData([]);
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      field.importFileName = 'countries.dat';
      await pumpView(tester, AssTraImportView(field));
      expect(find.textContaining('$textImportCheckDataOf\ncountries.dat', findRichText: true), findsOneWidget);
      // the area is an input of its own, the title does not show it
      expect(find.byWidgetPredicate((widget) => widget is RichText && widget.text.toPlainText().contains('Geography')), findsNothing);
      expect(find.widgetWithText(TextFormField, 'Geography'), findsOneWidget);
    });

    testWidgets('a file with ambiguous keys shows examples and can only be reversed', (tester) async {
      initRuntimeData([]);
      var field = KnowledgeField.formString('Geography\nContinent # Country\nName a country in <>!\nOn which continent is <>?\n'
          'Südamerika # Brasilien\nSüdamerika # Peru\nEuropa # Island\nAsien # China\nOzeanien # Australien');
      field.importFileName = 'continents.dat';
      await pumpView(tester, AssTraImportView(field));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('$textImportCheckDataOf\ncontinents.dat', findRichText: true), findsOneWidget);
      expect(find.text(textImportAmbiguousKeys), findsOneWidget);
      expect(tester.widget<Text>(find.text('Südamerika # Brasilien\nSüdamerika # Peru')).style!.color, Colors.red);
      expect(tester.widget<Text>(find.text('Brasilien # Südamerika\nPeru # Südamerika')).style!.color, Colors.green.shade700);
      // area, key name and value name, no import as it is
      expect(find.byType(AsstraStringInput), findsNWidgets(3));
      expect(find.text('# Associations:'), findsNothing);
      expect(find.widgetWithText(ElevatedButton, textMainOkButtonText), findsNothing);
      expect(find.widgetWithText(ElevatedButton, textImportReverseButtonText), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, textMainCancelButtonText), findsOneWidget);

      // inputs changed before reversing are taken over and swapped
      await tester.enterText(find.widgetWithText(TextFormField, 'Country'), 'State');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textImportReverseButtonText));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('$textImportCheckReversedDataOf\ncontinents.dat', findRichText: true), findsOneWidget);
      expect(find.text(textImportAmbiguousKeys), findsNothing);
      expect(find.widgetWithText(ElevatedButton, textImportReverseButtonText), findsNothing);
      expect(find.widgetWithText(ElevatedButton, textMainOkButtonText), findsOneWidget);
      expect(find.text('5'), findsOneWidget); // # Associations

      List<String> inputValues = tester.widgetList<TextFormField>(find.byType(TextFormField)).map((field) => field.initialValue ?? '').toList();
      expect(inputValues, ['Geography', 'State', 'Continent', 'On which continent is <>?', 'Name a country in <>!']);
    });

    testWidgets('a question without <> cannot be imported, the message says what it needs', (tester) async {
      initRuntimeData([]);
      await pumpView(tester, AssTraImportView(fieldWithAmbiguousValues('Name a country in <>!')));
      final forwardField = find.descendant(of: find.byWidgetPredicate((widget) => widget is AsstraStringInput && widget.name == 'Forwards Question'),
                                           matching: find.byType(TextFormField));
      final okButton = find.widgetWithText(ElevatedButton, textMainOkButtonText);
      expect(tester.widget<ElevatedButton>(okButton).onPressed, isNotNull);
      expect(find.text(textImportQuestionWithoutPlaceholder), findsNothing);

      await tester.enterText(forwardField, 'Which country is it?');
      await tester.pump();
      expect(tester.widget<ElevatedButton>(okButton).onPressed, isNull);
      expect(find.text(textImportQuestionWithoutPlaceholder), findsOneWidget);

      await tester.enterText(forwardField, 'Which country is <>?');
      await tester.pump();
      expect(tester.widget<ElevatedButton>(okButton).onPressed, isNotNull);
      expect(find.text(textImportQuestionWithoutPlaceholder), findsNothing);
    });

    testWidgets('a file without ambiguous keys offers no reversal', (tester) async {
      initRuntimeData([]);
      await pumpView(tester, AssTraImportView(fieldWithAmbiguousValues('Name a country in <>!')));
      expect(find.widgetWithText(ElevatedButton, textImportReverseButtonText), findsNothing);
      expect(find.textContaining('several values'), findsNothing);
    });
  });


  group('import of a knowledge field which is known already', () {
    final okButton = find.widgetWithText(ElevatedButton, textMainOkButtonText);

    /// 'Country - Continent' of the area 'Geography' is known and has learned associations
    Future<KnowledgeField> pumpImportOf(WidgetTester tester, KnowledgeField imported) async {
      var known = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([known]);
      appRuntimeData.associationsLearned.forwardsLearned[known.id] = ['Peru'];
      appMainPage = AppMainPageController();
      var mainPage = AppMainPage(controller: appMainPage, title: 'AssTra', mainMenuTitle: 'Menu', mainMenuNames: const ['Library'],
                                 appPagesFuture: Future.value(<Widget>[const Text('main page')]));
      // like in the app: the main page is the first route, the import view is pushed on it
      await pumpView(tester, mainPage);
      await tester.pumpAndSettle();
      expect(find.text('main page'), findsOneWidget);
      unawaited(tester.state<NavigatorState>(find.byType(Navigator)).push(MaterialPageRoute(builder: (context) => AssTraImportView(imported))));
      await tester.pumpAndSettle();
      expect(find.text('main page'), findsNothing);
      return known;
    }

    /// Saving runs on in the background, in several steps which need the real time of the file access each:
    /// waits until [done], at most [maxSteps] steps.
    Future<void> waitForSaving(WidgetTester tester, {bool Function()? done, int maxSteps = 10}) async {
      for (var step = 0; step < maxSteps && !(done?.call() ?? false); step++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    testWidgets('the same area and names replace it after a confirmation, the progress with unchanged associations stays', (tester) async {
      var known = await pumpImportOf(tester, fieldWithAmbiguousValues('Name a country in <>!'));
      appRuntimeData.recentErrors[known.id] = [(key: 'Peru', reversed: false)];
      await tester.tap(okButton);
      await tester.pumpAndSettle();
      expect(find.textContaining(textDialogOverwriteTitle), findsOneWidget);

      await tester.tap(find.text('Yes, do it!'));
      // the main page is shown when everything is written
      await waitForSaving(tester, done: () => find.text('main page').evaluate().isNotEmpty, maxSteps: 300);

      expect(appRuntimeData.knowledgeFields, hasLength(1));
      expect(appRuntimeData.knowledgeFields.single, isNot(same(known)));
      expect(appRuntimeData.knowledgeFields.single.getName(), 'Country - Continent');
      expect(appRuntimeData.knowledgeFields.single.id, known.id);
      expect(appRuntimeData.associationsLearned.forwardsLearned[known.id], ['Peru']);
      expect(appRuntimeData.recentErrors[known.id], [(key: 'Peru', reversed: false)]);
      expect(find.text('main page'), findsOneWidget);
    });


    testWidgets('empty names cannot be saved, OK is offered when all names are filled in', (tester) async {
      initRuntimeData([]);
      var field = KnowledgeField.formString('\n # \n\n\nbr # 1\npe # 2\nis # 3\n');
      await pumpView(tester, AssTraImportView(field));
      expect(tester.takeException(), isNull);
      expect(find.text(textImportNamesInvalid), findsOneWidget);
      expect(tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, textMainOkButtonText)).onPressed, isNull);

      await tester.enterText(find.widgetWithText(TextFormField, 'Area'), 'Geography');
      await tester.enterText(find.widgetWithText(TextFormField, 'Key Name'), 'Country');
      await tester.enterText(find.widgetWithText(TextFormField, 'Value Name'), 'Number');
      await tester.pump();
      expect(find.text(textImportNamesInvalid), findsNothing);
      expect(tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, textMainOkButtonText)).onPressed, isNotNull);

      await tester.enterText(find.widgetWithText(TextFormField, 'Number'), '  ');
      await tester.pump();
      expect(find.text('Name cannot be empty'), findsOneWidget);
      expect(tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, textMainOkButtonText)).onPressed, isNull);
    });

    testWidgets('a file with an invalid line names the line, a failed import shows its message', (tester) async {
      initRuntimeData([]);
      var field = KnowledgeField.formString('Geography\nCountry # Continent\nOn which continent is <>?\n\nbr # 1\npe # 2 # 3\nis # 3\n');
      await pumpView(tester, AssTraImportView(field));
      expect(find.text(textImportInvalidLine.replaceFirst('<N>', '6')), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, textMainOkButtonText), findsNothing);

      await pumpView(tester, AssTraImportView(KnowledgeField.importFailed(textImportFileTooLarge)));
      expect(find.text(textImportFileTooLarge), findsOneWidget);
    });

    testWidgets('without the confirmation the known knowledge field stays', (tester) async {
      var known = await pumpImportOf(tester, fieldWithAmbiguousValues('Name a country in <>!'));
      await tester.tap(okButton);
      await tester.pumpAndSettle();

      await tester.tap(find.text('No, cancel.'));
      await tester.pumpAndSettle();
      await waitForSaving(tester);

      expect(appRuntimeData.knowledgeFields, [known]);
      expect(appRuntimeData.associationsLearned.forwardsLearned[known.id], ['Peru']);
      expect(find.text('main page'), findsOneWidget);
    });

    testWidgets('the same names in another area are a knowledge field of its own, nothing is replaced', (tester) async {
      var imported = KnowledgeField.formString('Atlas\nCountry # Continent\nOn which continent is <>?\nName a country in <>!\n'
          'Chile # Südamerika\nIsland # Europa\nChina # Asien\nJapan # Asien\nKenia # Afrika');
      var known = await pumpImportOf(tester, imported);
      await tester.tap(okButton);
      await tester.pumpAndSettle();
      await waitForSaving(tester);

      expect(find.byType(AlertDialog), findsNothing);
      expect(appRuntimeData.knowledgeFields, hasLength(2));
      expect(appRuntimeData.knowledgeFields.map((field) => field.getName()).toSet(), {'Country - Continent'});
      expect(appRuntimeData.knowledgeFields.map((field) => field.knowledgeArea).toSet(), {'Geography', 'Atlas'});
      expect(appRuntimeData.knowledgeFields.map((field) => field.id).toSet(), hasLength(2));
      expect(appRuntimeData.knowledgeFields.first, same(known));
      expect(appRuntimeData.associationsLearned.forwardsLearned[known.id], ['Peru']);
    });
  });
  group('overview of the knowledge management', () {
    testWidgets('each action is a button of its own, one tap opens the list of its knowledge fields', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      await pumpView(tester, const AssTraManageKnowledgeView());

      for (var action in KnowledgeBaseManagementAction.values) {
        expect(find.widgetWithText(ElevatedButton, action.displayValue), findsOneWidget);
      }
      expect(find.widgetWithText(ElevatedButton, textMainOkButtonText), findsNothing);
      expect(find.byType(DropdownButton<String>), findsNothing);
      Color? colorOf(KnowledgeBaseManagementAction action) =>
          tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, action.displayValue)).style?.backgroundColor?.resolve({});
      expect(colorOf(KnowledgeBaseManagementAction.import), Colors.purple.shade700);
      expect(colorOf(KnowledgeBaseManagementAction.export), Colors.blue.shade700);
      expect(colorOf(KnowledgeBaseManagementAction.delete), Colors.orange.shade700);

      await tester.tap(find.widgetWithText(ElevatedButton, KnowledgeBaseManagementAction.delete.displayValue));
      await tester.pump();
      expect(find.text(textDeleteSelection), findsOneWidget); // the list of knowledge fields to delete
      expect(find.text(textExportSelection), findsNothing);
    });

    testWidgets('every visit starts with the four actions, none of them preselected', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      // the page widget is made once when the app starts and shown again and again
      var page = const AssTraManageKnowledgeView();

      await pumpView(tester, page);
      await tester.tap(find.widgetWithText(ElevatedButton, KnowledgeBaseManagementAction.export.displayValue));
      await tester.pump();
      expect(find.text(textExportSelection), findsOneWidget);

      await pumpView(tester, const SizedBox()); // left through the main menu
      await pumpView(tester, page);

      expect(find.text(textExportSelection), findsNothing);
      for (var action in KnowledgeBaseManagementAction.values) {
        expect(find.widgetWithText(ElevatedButton, action.displayValue), findsOneWidget);
      }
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

    testWidgets('keys and values are saved without the spaces around them, as the export file would give them back', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.byIcon(addIcon));
      await tester.pump();
      await tester.enterText(find.byType(TextFormField).at(0), '  Chile ');
      await tester.enterText(find.byType(TextFormField).at(1), ' Südamerika  ');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textMainOkButtonText));
      await tester.pump();

      expect(field.keyValuePairs.keys.first, 'Chile');
      expect(field.keyValuePairs['Chile'], 'Südamerika');
    });

    testWidgets('a separator or a line break in key or value cannot be saved', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.byIcon(addIcon));
      await tester.pump();
      for (var invalid in ['Chi#le', 'Chi\nle']) {
        await tester.enterText(find.byType(TextFormField).at(0), invalid);
        await tester.enterText(find.byType(TextFormField).at(1), 'Südamerika');
        await tester.pump();
        expect(find.text(textKeyValueInvalid), findsOneWidget);
        expect(tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, textMainOkButtonText)).onPressed, isNull);
      }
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

    testWidgets('keys with hyphens: the learned filter finds them, deleting one keeps the learned state of the other', (tester) async {
      var field = KnowledgeField.formString('Geography\nCountry # Capital\nCapital of <>?\n\n'
          'Guinea # Conakry\nGuinea-Bissau # Bissau\nMali # Bamako\nChad # Ndjamena\nPeru # Lima');
      initRuntimeData([field]);
      appRuntimeData.associationsLearned.forwardsLearned[field.id] = ['Guinea', 'Guinea-Bissau'];
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.text('Forwards'));
      await tester.pump();
      expect(find.text('Guinea'), findsOneWidget);
      expect(find.text('Guinea-Bissau'), findsOneWidget);
      expect(find.text('Mali'), findsNothing);
      await tester.tap(find.text('Forwards'));
      await tester.pump();

      await tester.enterText(find.byType(TextFormField).first, 'Guinea-B');
      await tester.pump();
      await tester.tap(find.byIcon(deleteIcon));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes, do it!'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(field.keyValuePairs.keys, ['Guinea', 'Mali', 'Chad', 'Peru']);
      expect(appRuntimeData.associationsLearned.forwardsLearned[field.id], ['Guinea']);
    });

    testWidgets('editing a key with a hyphen edits this association', (tester) async {
      var field = KnowledgeField.formString('Geography\nCountry # Capital\nCapital of <>?\n\n'
          'Guinea # Conakry\nGuinea-Bissau # Bissau\nMali # Bamako\nChad # Ndjamena\nPeru # Lima');
      initRuntimeData([field]);
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.text('Guinea-Bissau'));
      await tester.pump();
      await tester.enterText(find.byType(TextFormField).at(1), 'Bissau City');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textMainOkButtonText));
      await tester.pump();

      expect(field.keyValuePairs['Guinea-Bissau'], 'Bissau City');
      expect(field.keyValuePairs['Guinea'], 'Conakry');
    });

    testWidgets('tapping an association opens the edit page, changing the value keeps the position', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.text('Peru'));
      await tester.pump();
      expect(find.text(textEditAssociation), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Peru'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Südamerika'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(1), 'Afrika');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textMainOkButtonText));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(field.keyValuePairs.keys.toList(), ['Brasilien', 'Peru', 'Island', 'China', 'Japan']);
      expect(field.keyValuePairs['Peru'], 'Afrika');
      expect(find.text(textEditAssociation), findsNothing);
      expect(find.text('Afrika'), findsOneWidget);
    });

    testWidgets('changing the key of an association keeps the position and forgets the learned state of the old key', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      appRuntimeData.associationsLearned.forwardsLearned[field.id] = ['Peru'];
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.text('Peru'));
      await tester.pump();
      await tester.enterText(find.byType(TextFormField).at(0), 'Chile');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textMainOkButtonText));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(field.keyValuePairs.keys.toList(), ['Brasilien', 'Chile', 'Island', 'China', 'Japan']);
      expect(appRuntimeData.associationsLearned.forwardsLearned[field.id] ?? [], isNot(contains('Peru')));
    });

    testWidgets('changing the value of an association forgets its learned state and recent errors, the others keep theirs', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      appRuntimeData.associationsLearned.forwardsLearned[field.id] = ['Peru', 'Island'];
      appRuntimeData.associationsLearned.backwardsLearned[field.id] = ['Peru', 'China'];
      appRuntimeData.recentErrors[field.id] = [(key: 'Peru', reversed: false), (key: 'Island', reversed: true)];
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.text('Peru'));
      await tester.pump();
      await tester.enterText(find.byType(TextFormField).at(1), 'Afrika');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textMainOkButtonText));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(field.keyValuePairs['Peru'], 'Afrika');
      expect(appRuntimeData.associationsLearned.forwardsLearned[field.id], ['Island']);
      expect(appRuntimeData.associationsLearned.backwardsLearned[field.id], ['China']);
      expect(appRuntimeData.recentErrors[field.id], [(key: 'Island', reversed: true)]);
    });

    testWidgets('changing only the key keeps nothing of the old key, saving the same value again keeps everything', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      appRuntimeData.associationsLearned.forwardsLearned[field.id] = ['Peru', 'Island'];
      appRuntimeData.recentErrors[field.id] = [(key: 'Peru', reversed: false), (key: 'Island', reversed: false)];
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.text('Island'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textMainOkButtonText)); // nothing changed
      await tester.pump();
      expect(appRuntimeData.associationsLearned.forwardsLearned[field.id], ['Peru', 'Island']);

      await tester.tap(find.text('Peru'));
      await tester.pump();
      await tester.enterText(find.byType(TextFormField).at(0), 'Chile');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textMainOkButtonText));
      await tester.pump();

      expect(appRuntimeData.associationsLearned.forwardsLearned[field.id], ['Island']);
      expect(appRuntimeData.recentErrors[field.id], [(key: 'Island', reversed: false)]);
    });

    testWidgets('overwriting an association with another value forgets what was learned of it', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      appRuntimeData.associationsLearned.forwardsLearned[field.id] = ['Peru', 'Island'];
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.byIcon(addIcon));
      await tester.pump();
      await tester.enterText(find.byType(TextFormField).at(0), 'Peru');
      await tester.enterText(find.byType(TextFormField).at(1), 'Afrika');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textMainOkButtonText));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes, do it!'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(field.keyValuePairs['Peru'], 'Afrika');
      expect(appRuntimeData.associationsLearned.forwardsLearned[field.id], ['Island']);
    });

    testWidgets('deleting an association forgets its recent errors as well', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      appRuntimeData.recentErrors[field.id] = [(key: 'Japan', reversed: false), (key: 'China', reversed: true)];
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.enterText(find.byType(TextFormField).first, 'Japan');
      await tester.pump();
      await tester.tap(find.byIcon(deleteIcon));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes, do it!'));
      await tester.pumpAndSettle();

      expect(field.keyValuePairs.containsKey('Japan'), isFalse);
      expect(appRuntimeData.recentErrors[field.id], [(key: 'China', reversed: true)]);
    });

    testWidgets('cancel leaves the edit page without a change', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.text('Peru'));
      await tester.pump();
      await tester.enterText(find.byType(TextFormField).at(1), 'Afrika');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, textMainCancelButtonText));
      await tester.pump();

      expect(find.text(textEditAssociation), findsNothing);
      expect(field.keyValuePairs['Peru'], 'Südamerika');
    });

    testWidgets('the edit fields are text areas that grow with the number of lines', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      await tester.tap(find.text('Peru'));
      await tester.pump();
      var before = tester.getSize(find.byType(TextFormField).at(1)).height;
      await tester.enterText(find.byType(TextFormField).at(1), 'line 1\nline 2\nline 3\nline 4');
      await tester.pump();

      var fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(fields.every((textField) => textField.maxLines == null), isTrue);
      expect(tester.getSize(find.byType(TextFormField).at(1)).height, greaterThan(before));
      expect(tester.takeException(), isNull);
    });

    testWidgets('long keys and values are abbreviated in the list without an exception', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      field.addKeyValuePairAsFirst('K' * 300, 'a very long value ' * 30);
      field.addKeyValuePairAsFirst('multi\nline\nkey', 'multi\nline\nvalue');
      initRuntimeData([field]);
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      expect(tester.takeException(), isNull);
      for (var text in [tester.widget<Text>(find.text('multi line key')), tester.widget<Text>(find.text('multi line value'))]) {
        expect(text.overflow, TextOverflow.ellipsis);
        expect(text.maxLines, 1);
      }
      // the hyphen stays in the middle, key and value use one half each
      var hyphens = find.text(' - ');
      for (var i = 0; i < hyphens.evaluate().length; i++) {
        expect(tester.getCenter(hyphens.at(i)).dx, closeTo(400, 1));
      }
      var longKey = tester.getRect(find.text('K' * 300));
      expect(longKey.right, lessThanOrEqualTo(400));
    });

    testWidgets('short key and value are shown around the hyphen in the middle', (tester) async {
      var field = fieldWithAmbiguousValues('Name a country in <>!');
      initRuntimeData([field]);
      await pumpView(tester, AssTraViewKnowledgeFieldView(field));

      expect(tester.getRect(find.text('Peru')).right, lessThanOrEqualTo(400));
      expect(tester.getRect(find.text('Südamerika').last).left, greaterThanOrEqualTo(400));
    });
  });
}
