import 'dart:io';

import 'package:asstra/1.library.train.and.play/do.execution.dart';
import 'package:asstra/1.library.train.and.play/do.train_and_play.dart';
import 'package:asstra/1.library.train.and.play/texts/text.execution.dart';
import 'package:asstra/1.library.train.and.play/view.3execution.dart';
import 'package:asstra/1.library.train.and.play/view.4results.dart';
import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/4.view.hall.of.fame/do.halloffame.dart';
import 'package:asstra/4.view.hall.of.fame/view.halloffame.newentry.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/5.change.configuration/text.configuration.dart';
import 'package:asstra/5.change.configuration/view.configuration.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/widgets/app_main_page.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/text.main.dart';
import 'package:asstra/4.view.hall.of.fame/text.halloffame.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// The main page is the first route of the app, every other page is pushed on it. Going back to the main page
/// closes the pages above it; it must never be pushed once more, because then "Back" runs through old pages.
void main() {
  late Directory hiveDir;

  setUpAll(() {
    hiveDir = Directory.systemTemp.createTempSync('asstra_navigation_test');
    Hive.init(hiveDir.path);
    if (! Hive.isAdapterRegistered(HallOfFameEntryAdapter().typeId)) Hive.registerAdapter(HallOfFameEntryAdapter());
  });

  tearDownAll(() {
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  late KnowledgeField field;

  setUp(() {
    field = KnowledgeField('Area', 'Key', 'Value', KnowledgeFieldType.oneWay.name, 'What is <X>?', '', id: 'fKeyValue');
    for (var i = 0; i < 6; i++) {
      field.addKeyValuePair('key $i', 'value $i');
    }
    appRuntimeData = AssTraRuntimeData(false,
        AssTraConfig.fromString('millisToWaitForNewQuest=100'),
        AppLastValueSetting.fromString(''),
        [field],
        {},
        EndlessQuizProperties.fromString(''),
        AssociationsLearned());
    appRuntimeData.appHallOfFameData[field.id] = [];
  });

  /// The box is written in real time, which the clock of a test does not wait for.
  Future<void> waitFor(WidgetTester tester, bool Function() done) async {
    for (var step = 0; step < 300 && ! done(); step++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  /// the app as it runs: the main page with [pages] in a navigator
  Future<NavigatorState> pumpApp(WidgetTester tester, {List<Widget>? pages}) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    appMainPage = AppMainPageController();
    var mainPage = AppMainPage(controller: appMainPage, title: 'AssTra', mainMenuTitle: 'Menu', mainMenuNames: const ['Main'],
                               appPagesFuture: Future.value(pages ?? <Widget>[const Text('main page')]));
    await tester.pumpWidget(MaterialApp(home: mainPage));
    await tester.pumpAndSettle();
    return tester.state<NavigatorState>(find.byType(Navigator));
  }

  ExecResult resultOf({int questsOk = 1, int questsDone = 5}) =>
      ExecResult(const MatchConfig(DirectionMode.forwards, 5), [field], 1000, questsDone, questsOk, 6, 0);

  Future<void> pushOnMainPage(WidgetTester tester, NavigatorState navigator, Widget page) async {
    navigator.push(MaterialPageRoute<void>(builder: (context) => page));
    await tester.pumpAndSettle();
  }

  final okButton = find.widgetWithText(ElevatedButton, textMainOkButtonText);

  testWidgets('Save in the configuration leaves nothing above the main page', (tester) async {
    var navigator = await pumpApp(tester, pages: [AssTraConfigView(appRuntimeData.appConfigData)]);
    expect(find.byType(AssTraConfigView), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, textConfigSaveButton));
    await tester.pumpAndSettle();

    expect(navigator.canPop(), isFalse);
    expect(find.byType(AssTraConfigView, skipOffstage: false), findsOneWidget); // the default page shown anew, not a second one
  });

  testWidgets('"OK" on the results leaves the main page as the only route, however many pages were opened', (tester) async {
    var navigator = await pumpApp(tester);
    await pushOnMainPage(tester, navigator, const Text('start dialog'));
    await pushOnMainPage(tester, navigator, const Text('execution'));
    await pushOnMainPage(tester, navigator, AssTraExecResultView(execResult: resultOf()));

    await tester.tap(okButton);
    await tester.pumpAndSettle();

    expect(find.text('main page'), findsOneWidget);
    expect(find.text('start dialog', skipOffstage: false), findsNothing);
    expect(find.text('execution', skipOffstage: false), findsNothing);
    expect(find.byType(AssTraExecResultView, skipOffstage: false), findsNothing);
    expect(navigator.canPop(), isFalse);
  });

  testWidgets('"OK" on a new hall of fame entry which is not shown leaves the main page as the only route', (tester) async {
    var navigator = await pumpApp(tester);
    var newEntryView = AssTraHallOfFameNewEntryView(execResult: resultOf(questsOk: 5));
    await pushOnMainPage(tester, navigator, newEntryView);

    await tester.tap(find.text(textToHallOfFameToggleButtonText)); // "Skip High-Score list": OK leads to the main page
    await tester.pump();
    await tester.tap(okButton);
    await tester.pump();
    await waitFor(tester, () => find.text('main page').evaluate().isNotEmpty);
    await tester.pumpAndSettle();

    expect(find.text('main page'), findsOneWidget);
    expect(navigator.canPop(), isFalse);
  });

  testWidgets('the default page is built anew when the main page is shown again', (tester) async {
    var built = 0;
    var navigator = await pumpApp(tester, pages: [Builder(builder: (context) {
      built++;
      return const Text('default page');
    })]);
    expect(built, 1);
    await pushOnMainPage(tester, navigator, AssTraExecResultView(execResult: resultOf()));

    await tester.tap(okButton);
    await tester.pumpAndSettle();

    expect(built, greaterThan(1));
    expect(find.text('default page'), findsOneWidget);
    expect(navigator.canPop(), isFalse);
  });

  group('Break in the training', () {
    final breakButton = find.widgetWithText(ElevatedButton, textExecutionBreak);

    /// the training of the field of the test, pushed on the main page
    Future<(NavigatorState, ExecutionSession)> pumpTraining(WidgetTester tester) async {
      var navigator = await pumpApp(tester);
      var session = ExecutionSession(appRuntimeData, knowledgeFields: [field], execConfig: const TrainingConfig(DirectionMode.forwards, TrainingMode.muchKnowledge));
      await pushOnMainPage(tester, navigator, AssTraExecutionView(session: session));
      return (navigator, session);
    }

    testWidgets('a second press before the view is rebuilt shows the results once', (tester) async {
      var (navigator, _) = await pumpTraining(tester);

      // the navigator does not take taps while it changes the page, the press is made directly
      var onPressed = tester.widget<ElevatedButton>(breakButton).onPressed!;
      onPressed();
      onPressed();
      await tester.pumpAndSettle();

      expect(find.byType(AssTraExecResultView, skipOffstage: false), findsOneWidget);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.byType(AssTraExecResultView, skipOffstage: false), findsNothing);
      expect(find.byType(AssTraExecutionView), findsOneWidget);
    });

    testWidgets('while the next quest is due shows the results once, the training goes on after Back', (tester) async {
      var (navigator, session) = await pumpTraining(tester);
      await tester.tap(find.text(session.questData.correctAnswer)); // the next quest follows in 100 ms
      await tester.pump();

      await tester.tap(breakButton);
      await tester.pump(const Duration(seconds: 2)); // the next quest was due meanwhile
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(AssTraExecResultView, skipOffstage: false), findsOneWidget);

      navigator.pop();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AssTraExecResultView, skipOffstage: false), findsNothing);
      expect(find.byType(AssTraExecutionView), findsOneWidget);
      expect(session.questCounter, 2); // the next quest is shown now
    });

    testWidgets('and "OK" lead to the main page, with nothing left to go back to', (tester) async {
      var (navigator, _) = await pumpTraining(tester);
      await tester.tap(breakButton);
      await tester.pumpAndSettle();

      await tester.tap(okButton);
      await tester.pumpAndSettle();

      expect(find.text('main page'), findsOneWidget);
      expect(navigator.canPop(), isFalse);
    });

    testWidgets('the back arrow is a break too: the results are shown, Back goes on with the training', (tester) async {
      var (navigator, _) = await pumpTraining(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.byType(AssTraExecResultView, skipOffstage: false), findsOneWidget);
      navigator.pop();
      await tester.pumpAndSettle();

      expect(find.byType(AssTraExecResultView, skipOffstage: false), findsNothing);
      expect(find.byType(AssTraExecutionView), findsOneWidget);
    });

    testWidgets('the system back is a break too: the results are shown, Back goes on with the training', (tester) async {
      var (navigator, _) = await pumpTraining(tester);
      await tester.binding.handlePopRoute(); // the system back, as the platform sends it
      await tester.pumpAndSettle();
      expect(find.byType(AssTraExecResultView, skipOffstage: false), findsOneWidget);

      await tester.binding.handlePopRoute(); // the results are on top: this one leaves them, not the training
      await tester.pumpAndSettle();

      expect(find.byType(AssTraExecResultView, skipOffstage: false), findsNothing);
      expect(find.byType(AssTraExecutionView), findsOneWidget);
      expect(navigator.canPop(), isTrue);
    });
  });
}
