import 'dart:io';

import 'package:asstra/1.library.train.and.play/do.train_and_play.dart';
import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/4.view.hall.of.fame/do.halloffame.dart';
import 'package:asstra/4.view.hall.of.fame/view.halloffame.highscores.dart';
import 'package:asstra/4.view.hall.of.fame/view.halloffame.newentry.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

late Directory hiveDir;

void main() {
  setUpAll(() {
    hiveDir = Directory.systemTemp.createTempSync('asstra_hall_of_fame_test');
    Hive.init(hiveDir.path);
    if (! Hive.isAdapterRegistered(HallOfFameEntryAdapter().typeId)) Hive.registerAdapter(HallOfFameEntryAdapter());
  });

  tearDownAll(() {
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  KnowledgeField prepareRuntime() {
    var field = KnowledgeField('Area', 'Key', 'Value', 'oneWay', 'What is <X>?', 'What is <X>?', id: 'fKeyValue');
    appRuntimeData = AssTraRuntimeData(false,
        AssTraConfig.fromString(''),
        AppLastValueSetting.fromString(''),
        [field],
        {},
        EndlessQuizProperties.fromString(''),
        AssociationsLearned());
    appRuntimeData.appHallOfFameData[field.id] = [];
    return field;
  }

  Future<void> pumpNewEntry(WidgetTester tester, KnowledgeField field) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var execResult = ExecResult(const TrainingConfig(DirectionMode.forwards, TrainingMode.muchKnowledge), [field], 12000, 5, 5, 5, 0);
    await tester.pumpWidget(MaterialApp(home: AssTraHallOfFameNewEntryView(execResult: execResult)));
    await tester.pump();
  }


  /// The box is written in real time, which the clock of a test does not wait for.
  Future<void> waitFor(WidgetTester tester, bool Function() done) async {
    for (var step = 0; step < 300 && ! done(); step++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }
  final okButton = find.widgetWithText(ElevatedButton, textMainOkButtonText);

  testWidgets('"Back" and another "OK" do not save the result a second time', (tester) async {
    var field = prepareRuntime();
    await pumpNewEntry(tester, field);

    await tester.tap(okButton);
    await tester.pump();
    await waitFor(tester, () => find.byType(AssTraHallOfFameHighScoreView).evaluate().isNotEmpty);
    await tester.pump(const Duration(seconds: 1)); // no settling: the animated text of the list repeats forever
    expect(find.byType(AssTraHallOfFameHighScoreView), findsOneWidget);
    expect(appRuntimeData.appHallOfFameData[field.id], hasLength(1));

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.byType(AssTraHallOfFameNewEntryView), findsOneWidget);

    await tester.tap(okButton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AssTraHallOfFameHighScoreView), findsOneWidget);
    expect(appRuntimeData.appHallOfFameData[field.id], hasLength(1));
  });

  group('the name of the entry', () {
    ElevatedButton okButtonWidget(WidgetTester tester) => tester.widget<ElevatedButton>(okButton);

    testWidgets('without a name "OK" is disabled and saves nothing', (tester) async {
      var field = prepareRuntime();
      await pumpNewEntry(tester, field);
      expect(okButtonWidget(tester).onPressed, isNotNull); // preset name

      for (var empty in ['', '   ']) {
        await tester.enterText(find.byType(TextFormField), empty);
        await tester.pump();
        expect(okButtonWidget(tester).onPressed, isNull, reason: 'name "$empty"');
        await tester.tap(okButton, warnIfMissed: false);
        await tester.pump();
        expect(appRuntimeData.appHallOfFameData[field.id], isEmpty);
        expect(find.byType(AssTraHallOfFameHighScoreView), findsNothing);
      }

      await tester.enterText(find.byType(TextFormField), 'Anna');
      await tester.pump();
      expect(okButtonWidget(tester).onPressed, isNotNull);
    });

    testWidgets('the spaces around the name are not saved', (tester) async {
      var field = prepareRuntime();
      await pumpNewEntry(tester, field);
      await tester.enterText(find.byType(TextFormField), '  Anna ');
      await tester.pump();

      await tester.tap(okButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(appRuntimeData.appHallOfFameData[field.id]!.map((entry) => entry.name), ['Anna']);
    });
  });

  group('a full hall of fame', () {
    /// ten entries, all without error: the one with more quests is better, so P10 is the best and P1 the worst;
    /// the new entry ('Me', 5 of 5) is in the middle
    List<HallOfFameEntry> fullList() => [for (var i = 1; i <= 10; i++) HallOfFameEntry(i, 'P$i', 't$i', 1000, 'Forwards')];

    Future<List<String>> saveNewEntry(WidgetTester tester, List<HallOfFameEntry> before) async {
      var field = prepareRuntime();
      appRuntimeData.appHallOfFameData[field.id] = before;
      await pumpNewEntry(tester, field);
      await tester.tap(okButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      return appRuntimeData.appHallOfFameData[field.id]!.map((entry) => entry.name).toList();
    }

    testWidgets('a new entry pushes the worst one out, not the best', (tester) async {
      var names = await saveNewEntry(tester, fullList());

      expect(names, hasLength(10));
      expect(names, contains('Me'));
      expect(names, contains('P10'));
      expect(names, isNot(contains('P1')));
    });

    testWidgets('the order in which the list was saved does not matter', (tester) async {
      var names = await saveNewEntry(tester, fullList().reversed.toList());

      expect(names, hasLength(10));
      expect(names, containsAll(['P10', 'P9', 'P8', 'Me']));
      expect(names, isNot(contains('P1')));
    });

    testWidgets('a list which is not full only grows', (tester) async {
      var names = await saveNewEntry(tester, fullList().sublist(0, 9));

      expect(names, hasLength(10));
      expect(names.toSet(), {for (var i = 1; i <= 9; i++) 'P$i', 'Me'});
    });
  });
}
