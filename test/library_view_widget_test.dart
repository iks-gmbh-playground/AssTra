import 'dart:io';

import 'package:asstra/1.library.train.and.play/texts/text.library.dart';
import 'package:asstra/1.library.train.and.play/view.1library.dart';
import 'package:asstra/1.library.train.and.play/view.2startdialog.dart';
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
    // switching the list mode persists the last used settings
    hiveDir = Directory.systemTemp.createTempSync('asstra_library_test');
    Hive.init(hiveDir.path);
  });

  tearDownAll(() {
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  setUp(() {
    createTestAppRuntimeData();
  });

  /// the headline of the field list of an area: the area name in quotes (bold, so a rich text)
  Finder areaHeadline(String area) => find.text('"$area":', findRichText: true);

  Future<AssTraLibrary> pumpLibrary(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var library = AssTraLibrary(libraryData: appRuntimeData.knowledgeFields);
    await tester.pumpWidget(MaterialApp(home: library));
    return library;
  }

  Future<void> tapModeButton(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pump();
  }

  Finder modeButtonWithText(String text) => find.widgetWithText(ElevatedButton, text);

  bool isHighlighted(WidgetTester tester, String text) {
    return tester.widget<ElevatedButton>(modeButtonWithText(text)).style == pressedButtonStyle;
  }

  AreaSelectionMode? selectedAreaSelectionMode(WidgetTester tester) {
    var goToFieldListHighlighted = isHighlighted(tester, textLibraryAreaGoToFieldList);
    var chooseAsWholeHighlighted = isHighlighted(tester, textLibraryAreaChooseAsWhole);
    // exactly one of both buttons is highlighted
    if (goToFieldListHighlighted == chooseAsWholeHighlighted) return null;
    return goToFieldListHighlighted ? AreaSelectionMode.goToFieldList : AreaSelectionMode.chooseAsWhole;
  }

  group('area overview', () {
    testWidgets('shows both mode buttons with "go to field list" highlighted', (WidgetTester tester) async {
      await pumpLibrary(tester);

      expect(find.text(textLibraryListKnowledgeArea), findsOneWidget);
      expect(find.byIcon(libraryFilterAreaIcon), findsOneWidget);
      expect(modeButtonWithText(textLibraryAreaGoToFieldList), findsOneWidget);
      expect(modeButtonWithText(textLibraryAreaChooseAsWhole), findsOneWidget);
      expect(selectedAreaSelectionMode(tester), AreaSelectionMode.goToFieldList);
      expect(find.text('Physics (3)'), findsOneWidget);
      expect(find.text('Chemistry (2)'), findsOneWidget);
      expect(find.text('Geography (2)'), findsOneWidget);
    });

    testWidgets('only one mode button is highlighted at a time', (WidgetTester tester) async {
      await pumpLibrary(tester);

      await tapModeButton(tester, textLibraryAreaChooseAsWhole);
      expect(selectedAreaSelectionMode(tester), AreaSelectionMode.chooseAsWhole);

      // tapping the highlighted button again keeps it highlighted
      await tapModeButton(tester, textLibraryAreaChooseAsWhole);
      expect(selectedAreaSelectionMode(tester), AreaSelectionMode.chooseAsWhole);

      await tapModeButton(tester, textLibraryAreaGoToFieldList);
      expect(selectedAreaSelectionMode(tester), AreaSelectionMode.goToFieldList);
    });

    testWidgets('app bar offers training only while a knowledge field is still to be chosen', (WidgetTester tester) async {
      await pumpLibrary(tester);
      expect(find.text('Train or Play'), findsOneWidget);

      await tapModeButton(tester, textLibraryAreaChooseAsWhole);
      expect(find.text('Play'), findsOneWidget);
      expect(find.text('Train or Play'), findsNothing);
    });

    testWidgets('choosing an area as a whole opens the start dialog for all its fields', (WidgetTester tester) async {
      await pumpLibrary(tester);

      await tapModeButton(tester, textLibraryAreaChooseAsWhole);
      await tester.tap(find.text('Physics (3)'));
      await tester.pumpAndSettle();

      var startDialog = tester.widget<AssTraStartDialog>(find.byType(AssTraStartDialog));
      expect(startDialog.knowledgeFields.map((field) => field.getName()).toSet(),
             {'physicist - discovery', 'quantity - unit', 'name - formula'});
      expect(find.text(textLibraryListKnowledgeFieldOfArea), findsNothing);
    });
  });

  group('fields of area view', () {
    testWidgets('go to field list shows the fields of the chosen area only', (WidgetTester tester) async {
      await pumpLibrary(tester);

      await tester.tap(find.text('Physics (3)'));
      await tester.pump();

      expect(find.text(textLibraryListKnowledgeFieldOfArea), findsOneWidget);
      expect(areaHeadline('Physics'), findsOneWidget);
      expect(find.byIcon(libraryFilterFieldsOfAreaIcon), findsOneWidget);
      expect(find.byIcon(libraryFilterAreaIcon), findsNothing);
      expect(find.text(textLibraryAreaChooseAsWhole), findsNothing);
      expect(find.byType(AssTraStartDialog), findsNothing);

      expect(find.text('physicist - discovery (0)'), findsOneWidget);
      expect(find.text('quantity - unit (0)'), findsOneWidget);
      expect(find.text('name - formula (0)'), findsOneWidget);
      expect(find.text('element - symbol (0)'), findsNothing);
      expect(find.text('country - capital (0)'), findsNothing);
      expect(find.text(textLibraryListKnowledgeArea), findsNothing);
    });

    testWidgets('search row depends on the number of fields in the area', (WidgetTester tester) async {
      var minSize = appRuntimeData.appConfigData.getMinListSizeToShowSearchField();
      var bigArea = KnowledgeField('Biology', 'animal', 'class', KnowledgeFieldType.oneWay.name, '', '');
      appRuntimeData.knowledgeFields.add(bigArea);
      for (var i = 0; i < minSize; i++) {
        appRuntimeData.knowledgeFields.add(KnowledgeField('Biology', 'animal $i', 'class', KnowledgeFieldType.oneWay.name, '', ''));
      }
      await pumpLibrary(tester);

      // Physics has three fields only, although the whole library is above the limit
      expect(appRuntimeData.knowledgeFields.length, greaterThan(minSize));
      await tester.tap(find.text('Physics (3)'));
      await tester.pump();
      expect(find.byIcon(searchIcon), findsNothing);

      await tester.tap(find.byIcon(libraryFilterFieldsOfAreaIcon));
      await tester.pump();
      await tester.tap(find.text('Biology (${minSize + 1})'));
      await tester.pump();
      expect(find.byIcon(searchIcon), findsOneWidget);
    });

    testWidgets('icon leads back to the area overview and keeps the mode selection', (WidgetTester tester) async {
      await pumpLibrary(tester);

      await tester.tap(find.text('Chemistry (2)'));
      await tester.pump();
      expect(areaHeadline('Chemistry'), findsOneWidget);

      await tester.tap(find.byIcon(libraryFilterFieldsOfAreaIcon));
      await tester.pump();
      expect(find.text(textLibraryListKnowledgeArea), findsOneWidget);
      expect(find.byIcon(libraryFilterAreaIcon), findsOneWidget);
      expect(find.text('Physics (3)'), findsOneWidget);
      expect(selectedAreaSelectionMode(tester), AreaSelectionMode.goToFieldList);
    });

    testWidgets('can be entered for another area after coming back to the area overview', (WidgetTester tester) async {
      await pumpLibrary(tester);

      await tester.tap(find.text('Chemistry (2)'));
      await tester.pump();
      await tester.tap(find.byIcon(libraryFilterFieldsOfAreaIcon));
      await tester.pump();
      await tester.tap(find.text('Geography (2)'));
      await tester.pump();

      expect(areaHeadline('Geography'), findsOneWidget);
      expect(find.text('country - capital (0)'), findsOneWidget);
      expect(find.text('country - continent (0)'), findsOneWidget);
      expect(find.text('element - symbol (0)'), findsNothing);
    });

    testWidgets('choosing a field opens the start dialog for this field only', (WidgetTester tester) async {
      await pumpLibrary(tester);

      await tester.tap(find.text('Physics (3)'));
      await tester.pump();
      await tester.tap(find.text('quantity - unit (0)'));
      await tester.pumpAndSettle();

      var startDialog = tester.widget<AssTraStartDialog>(find.byType(AssTraStartDialog));
      expect(startDialog.knowledgeFields.map((field) => field.getName()), ['quantity - unit']);
    });

    testWidgets('view is kept when the library page is built again', (WidgetTester tester) async {
      var library = await pumpLibrary(tester);

      await tester.tap(find.text('Physics (3)'));
      await tester.pump();

      // the main menu builds the very same library widget again with a new state
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(home: library));

      expect(find.text(textLibraryListKnowledgeFieldOfArea), findsOneWidget);
      expect(areaHeadline('Physics'), findsOneWidget);
    });

    testWidgets('falls back to the area overview when the area does not exist anymore', (WidgetTester tester) async {
      var library = await pumpLibrary(tester);

      await tester.tap(find.text('Physics (3)'));
      await tester.pump();
      appRuntimeData.knowledgeFields.removeWhere((field) => field.knowledgeArea == 'Physics');

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(home: library));

      expect(find.text(textLibraryListKnowledgeArea), findsOneWidget);
      expect(find.text('Physics (3)'), findsNothing);
      expect(find.text('Chemistry (2)'), findsOneWidget);
    });
  });

  group('recent errors', () {
    /// adds [number] associations to the knowledge field, all of them answered wrong
    void addRecentErrors(String knowledgeFieldName, int number) {
      var field = appRuntimeData.getKnowledgeField(knowledgeFieldName);
      for (var i = 0; i < number; i++) {
        field.addKeyValuePair('key $i', 'value $i');
        appRuntimeData.recentErrors.putIfAbsent(knowledgeFieldName, () => []).add((key: 'key $i', reversed: false));
      }
    }

    testWidgets('area is not shown with three recent errors only', (WidgetTester tester) async {
      addRecentErrors('country - capital', 2);
      addRecentErrors('element - symbol', 1);
      await pumpLibrary(tester);
      expect(find.textContaining(textLibraryRecentErrorsArea), findsNothing);
    });

    testWidgets('area is shown first with more than three recent errors', (WidgetTester tester) async {
      addRecentErrors('country - capital', 3);
      addRecentErrors('element - symbol', 1);
      await pumpLibrary(tester);
      expect(find.text('$textLibraryRecentErrorsArea (2)'), findsOneWidget);
      expect(tester.getTopLeft(find.text('$textLibraryRecentErrorsArea (2)')).dy,
             lessThan(tester.getTopLeft(find.text('Physics (3)')).dy));
    });

    testWidgets('recent errors of deleted associations are not counted', (WidgetTester tester) async {
      addRecentErrors('country - capital', 4);
      appRuntimeData.getKnowledgeField('country - capital').keyValuePairs.remove('key 0');
      await pumpLibrary(tester);
      expect(find.textContaining(textLibraryRecentErrorsArea), findsNothing);
    });

    testWidgets('field list shows the knowledge fields with more than three recent errors only', (WidgetTester tester) async {
      addRecentErrors('country - capital', 4);
      addRecentErrors('element - symbol', 3);
      await pumpLibrary(tester);

      await tester.tap(find.text('$textLibraryRecentErrorsArea (2)'));
      await tester.pump();
      expect(areaHeadline(textLibraryRecentErrorsArea), findsOneWidget);
      expect(find.text('country - capital (4)'), findsOneWidget);
      expect(find.textContaining('element - symbol'), findsNothing);

      await tester.tap(find.text('country - capital (4)'));
      await tester.pumpAndSettle();
      var startDialog = tester.widget<AssTraStartDialog>(find.byType(AssTraStartDialog));
      expect(startDialog.recentErrorsMode, isTrue);
      expect(startDialog.knowledgeFields.single.getName(), 'country - capital');
      expect(startDialog.knowledgeFields.single.keyValuePairs.keys, ['key 0', 'key 1', 'key 2', 'key 3']);
    });

    testWidgets('choosing the area as a whole opens the start dialog for all fields reduced to their recent errors', (WidgetTester tester) async {
      addRecentErrors('country - capital', 4);
      addRecentErrors('element - symbol', 1);
      appRuntimeData.getKnowledgeField('element - symbol').addKeyValuePair('no error', 'value');
      await pumpLibrary(tester);

      await tapModeButton(tester, textLibraryAreaChooseAsWhole);
      await tester.tap(find.text('$textLibraryRecentErrorsArea (2)'));
      await tester.pumpAndSettle();

      var startDialog = tester.widget<AssTraStartDialog>(find.byType(AssTraStartDialog));
      expect(startDialog.recentErrorsMode, isTrue);
      var pairsPerField = {for (var field in startDialog.knowledgeFields) field.getName(): field.keyValuePairs.length};
      expect(pairsPerField, {'country - capital': 4, 'element - symbol': 1});
    });
  });

  group('field overview', () {
    testWidgets('lists all knowledge fields and leads back to the area overview', (WidgetTester tester) async {
      await pumpLibrary(tester);

      await tester.tap(find.byIcon(libraryFilterAreaIcon));
      await tester.pump();

      expect(find.text(textLibraryListKnowledgeField), findsOneWidget);
      expect(find.text('List of all Knowledge Fields:'), findsOneWidget);
      expect(find.byIcon(libraryFilterFieldIcon), findsOneWidget);
      expect(find.text(textLibraryAreaChooseAsWhole), findsNothing);
      expect(find.byType(ListView), findsOneWidget);
      for (var field in appRuntimeData.knowledgeFields) {
        expect(find.text('${field.getName()} (0)'), findsOneWidget);
      }

      await tester.tap(find.byIcon(libraryFilterFieldIcon));
      await tester.pump();

      expect(find.text(textLibraryListKnowledgeArea), findsOneWidget);
      expect(find.byIcon(libraryFilterAreaIcon), findsOneWidget);
    });

    testWidgets('choosing a field opens the start dialog for this field only', (WidgetTester tester) async {
      await pumpLibrary(tester);

      await tester.tap(find.byIcon(libraryFilterAreaIcon));
      await tester.pump();
      await tester.tap(find.text('element - symbol (0)'));
      await tester.pumpAndSettle();

      var startDialog = tester.widget<AssTraStartDialog>(find.byType(AssTraStartDialog));
      expect(startDialog.knowledgeFields.map((field) => field.getName()), ['element - symbol']);
    });
  });
}

createTestAppRuntimeData() {
  var fields = <KnowledgeField>[
    KnowledgeField('Physics', 'physicist', 'discovery', KnowledgeFieldType.oneWay.name, '', ''),
    KnowledgeField('Physics', 'quantity', 'unit', KnowledgeFieldType.oneWay.name, '', ''),
    KnowledgeField('Physics', 'name', 'formula', KnowledgeFieldType.twoWay.name, '', ''),
    KnowledgeField('Chemistry', 'element', 'symbol', KnowledgeFieldType.twoWay.name, '', ''),
    KnowledgeField('Chemistry', 'symbol', 'order number', KnowledgeFieldType.twoWay.name, '', ''),
    KnowledgeField('Geography', 'country', 'capital', KnowledgeFieldType.twoWay.name, '', ''),
    KnowledgeField('Geography', 'country', 'continent', KnowledgeFieldType.oneWay.name, '', ''),
  ];

  appRuntimeData = AssTraRuntimeData(false,
      AssTraConfig.fromString('numberOfAnswersInQuest=4'),
      AppLastValueSetting.fromString(""),
      fields,
      {},
      EndlessQuizProperties.fromString(""),
      AssociationsLearned.fromString(""));
}
