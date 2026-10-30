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

  testWidgets('"Back" and another "OK" do not save the result a second time', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var field = KnowledgeField('Area', 'Key', 'Value', 'oneWay', 'What is <X>?', 'What is <X>?', id: 'fKeyValue');
    appRuntimeData = AssTraRuntimeData(false,
        AssTraConfig.fromString(''),
        AppLastValueSetting.fromString(''),
        [field],
        {},
        EndlessQuizProperties.fromString(''),
        AssociationsLearned.fromString(''));
    appRuntimeData.appHallOfFameData[field.id] = [];
    var execResult = ExecResult(TrainingConfig(DirectionMode.forwards, TrainingMode.muchKnowledge), [field], 12000, 5, 5, 5, 0);

    await tester.pumpWidget(MaterialApp(home: AssTraHallOfFameNewEntryView(execResult: execResult)));
    await tester.pump();
    final okButton = find.widgetWithText(ElevatedButton, textMainOkButtonText);

    await tester.tap(okButton);
    await tester.pump();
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
}
