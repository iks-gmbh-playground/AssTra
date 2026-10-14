import 'package:asstra/1.library.train.and.play/texts/text.startdialog.dart';
import 'package:asstra/1.library.train.and.play/view.2startdialog.dart';
import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    appRuntimeData = AssTraRuntimeData(false,
        AssTraConfig.fromString(""),
        AppLastValueSetting.fromString(""),
        [],
        {},
        EndlessQuizProperties.fromString(""),
        AssociationsLearned.fromString(""));
  });

  KnowledgeField oneWayField(String name) {
    var field = KnowledgeField('Area', name, 'Value', KnowledgeFieldType.oneWay.name, 'What is <X>?', 'What is <X>?');
    for (var i = 0; i < 4; i++) {
      field.addKeyValuePair('key $i', 'answer $i');
    }
    return field;
  }

  Future<AssTraStartDialog> pumpStartDialog(WidgetTester tester, List<KnowledgeField> fields) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var dialog = AssTraStartDialog(knowledgeFields: fields);
    await tester.pumpWidget(MaterialApp(home: dialog));
    return dialog;
  }

  Finder modeButton(StartMode mode) => find.widgetWithText(ElevatedButton, mode.displayValue);
  Finder startButton() => find.widgetWithText(ElevatedButton, textStartdialogStartButton);
  bool startEnabled(WidgetTester tester) => tester.widget<ElevatedButton>(startButton()).onPressed != null;

  testWidgets('Learning button asks for the current knowledge and enables Start', (tester) async {
    var dialog = await pumpStartDialog(tester, [oneWayField('field')]);
    expect(modeButton(StartMode.learning), findsOneWidget);
    expect(find.text(textStartdialogKnowledgeQuestion), findsNothing);
    expect(startEnabled(tester), isFalse);

    await tester.tap(modeButton(StartMode.learning));
    await tester.pump();
    expect(dialog.learningButtonPressed, isTrue);
    expect(find.text(textStartdialogKnowledgeQuestion), findsOneWidget);
    expect(startEnabled(tester), isTrue);
  });

  testWidgets('Training, Game and Learning exclude each other', (tester) async {
    var dialog = await pumpStartDialog(tester, [oneWayField('field')]);
    await tester.tap(modeButton(StartMode.learning));
    await tester.pump();
    await tester.tap(modeButton(StartMode.training));
    await tester.pump();
    expect([dialog.trainingButtonPressed, dialog.playingButtonPressed, dialog.learningButtonPressed], [true, false, false]);
    expect(find.text(textStartdialogKnowledgeQuestion), findsOneWidget);

    await tester.tap(modeButton(StartMode.playing));
    await tester.pump();
    expect([dialog.trainingButtonPressed, dialog.playingButtonPressed, dialog.learningButtonPressed], [false, true, false]);
    expect(find.text(textStartdialogKnowledgeQuestion), findsNothing);

    await tester.tap(modeButton(StartMode.learning));
    await tester.pump();
    expect([dialog.trainingButtonPressed, dialog.playingButtonPressed, dialog.learningButtonPressed], [false, false, true]);
    expect(find.text(textStartdialogKnowledgeQuestion), findsOneWidget);

    await tester.tap(modeButton(StartMode.learning));
    await tester.pump();
    expect(dialog.learningButtonPressed, isFalse);
    expect(startEnabled(tester), isFalse);
  });

  testWidgets('Learning is not offered for a knowledge area', (tester) async {
    await pumpStartDialog(tester, [oneWayField('field 1'), oneWayField('field 2')]);
    expect(modeButton(StartMode.learning), findsNothing);
    expect(modeButton(StartMode.training), findsNothing);
  });
}
