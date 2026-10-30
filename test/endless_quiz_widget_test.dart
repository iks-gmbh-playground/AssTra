import 'dart:io';

import 'package:asstra/1.library.train.and.play/view.3execution.dart';
import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/3.endless.quiz/text.endlessquiz.dart';
import 'package:asstra/3.endless.quiz/view.quizExecution.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/do.main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory hiveDir;

  setUpAll(() {
    hiveDir = Directory.systemTemp.createTempSync('asstra_endless_quiz_test');
    Hive.init(hiveDir.path);
  });

  tearDownAll(() {
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  Future<void> pumpEndlessQuiz(WidgetTester tester, List<KnowledgeField> fields) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    appRuntimeData = AssTraRuntimeData(false,
        AssTraConfig.fromString(''),
        AppLastValueSetting.fromString(''),
        fields,
        {},
        EndlessQuizProperties.fromString(''),
        AssociationsLearned());
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: AssTraEndlessQuizView())));
    await tester.pump();
  }

  testWidgets('without knowledge fields the quiz says so instead of crashing', (tester) async {
    await pumpEndlessQuiz(tester, []);

    expect(tester.takeException(), isNull);
    expect(find.text(textEndlessQuizNoKnowledge), findsOneWidget);
    expect(find.byType(AssTraExecutionView), findsNothing);
  });

  testWidgets('with a knowledge field the quiz asks quests', (tester) async {
    var field = KnowledgeField('Area', 'Key', 'Value', KnowledgeFieldType.oneWay.name, 'What is <X>?', '');
    for (var i = 0; i < 6; i++) {
      field.addKeyValuePair('key $i', 'value $i');
    }

    await pumpEndlessQuiz(tester, [field]);

    expect(tester.takeException(), isNull);
    expect(find.text(textEndlessQuizNoKnowledge), findsNothing);
    expect(find.byType(AssTraExecutionView), findsOneWidget);
  });
}
