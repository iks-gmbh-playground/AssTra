import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/5.change.configuration/text.configuration.dart';
import 'package:asstra/5.change.configuration/view.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/widgets/integer_input.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/app.runtime.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpConfigView(WidgetTester tester, String config) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var configData = AssTraConfig.fromString(config);
    appRuntimeData = AssTraRuntimeData(false,
        configData,
        AppLastValueSetting.fromString(""),
        [],
        {},
        EndlessQuizProperties.fromString(""),
        AssociationsLearned());
    await tester.pumpWidget(MaterialApp(home: AssTraConfigView(configData)));
  }

  Finder answersInput() => find.byType(IntegerInput).last;
  /// the number shown by the input: the value is kept by the input itself
  int answersValue(WidgetTester tester) {
    var texts = tester.widgetList<RichText>(find.descendant(of: answersInput(), matching: find.byType(RichText)));
    return int.parse(texts.map((text) => text.text.toPlainText()).firstWhere((text) => int.tryParse(text) != null));
  }

  Future<void> tapAnswersButton(WidgetTester tester, String label, int times) async {
    final button = find.descendant(of: answersInput(), matching: find.widgetWithText(TextButton, label));
    for (var i = 0; i < times; i++) {
      await tester.tap(button);
      await tester.pump();
    }
  }

  testWidgets('number of answers per quest is shown with the configured value', (tester) async {
    await pumpConfigView(tester, 'numberOfAnswersInQuest=5');
    expect(find.textContaining('Number of answers per quest', findRichText: true), findsOneWidget);
    expect(answersValue(tester), 5);
  });

  testWidgets('description of number of answers per quest is only shown in the info dialog', (tester) async {
    await pumpConfigView(tester, 'numberOfAnswersInQuest=4');
    expect(find.textContaining(textConfigAnswersInQuestHelpText, findRichText: true), findsNothing);
    await tester.tap(find.byIcon(infoIcon));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining(textConfigAnswersInQuestHelpText, findRichText: true), findsOneWidget);
  });

  testWidgets('number of answers per quest stops at the upper limit', (tester) async {
    await pumpConfigView(tester, 'numberOfAnswersInQuest=7');
    await tapAnswersButton(tester, '+', 5);
    expect(answersValue(tester), maxAnswersInQuestAllowed);
  });

  testWidgets('number of answers per quest stops at the lower limit', (tester) async {
    await pumpConfigView(tester, 'numberOfAnswersInQuest=3');
    await tapAnswersButton(tester, '-', 5);
    expect(answersValue(tester), minAnswersInQuestAllowed);
  });
}
