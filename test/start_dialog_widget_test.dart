import 'dart:io';

import 'package:asstra/1.library.train.and.play/do.train_and_play.dart';
import 'package:asstra/1.library.train.and.play/texts/text.startdialog.dart';
import 'package:asstra/1.library.train.and.play/view.2startdialog.dart';
import 'package:asstra/1.library.train.and.play/view.3execution.dart';
import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/widgets/duration_input.dart';
import 'package:asstra/common/widgets/integer_input.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/app.runtime.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

late Directory hiveDir;

void main() {
  setUpAll(() {
    // starting persists the last choices
    hiveDir = Directory.systemTemp.createTempSync('asstra_start_dialog_test');
    Hive.init(hiveDir.path);
  });

  tearDownAll(() {
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  AssTraRuntimeData runtimeWith(List<KnowledgeField> fields) => AssTraRuntimeData(false,
      AssTraConfig.fromString(""),
      AppLastValueSetting.fromString(""),
      fields,
      {},
      EndlessQuizProperties.fromString(""),
      AssociationsLearned());

  setUp(() {
    appRuntimeData = runtimeWith([]);
  });

  KnowledgeField field(String name, KnowledgeFieldType type) {
    var field = KnowledgeField('Area', name, 'Value', type.name, 'What is <X>?', 'What is <X>?');
    for (var i = 0; i < 4; i++) {
      field.addKeyValuePair('key $i', 'answer $i');
    }
    return field;
  }

  KnowledgeField oneWayField(String name) => field(name, KnowledgeFieldType.oneWay);
  KnowledgeField twoWayField(String name) => field(name, KnowledgeFieldType.twoWay);

  Future<void> pumpStartDialog(WidgetTester tester, List<KnowledgeField> fields) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: AssTraStartDialog(knowledgeFields: fields)));
  }

  Finder modeButton(StartMode mode) => find.widgetWithText(ElevatedButton, mode.displayValue);
  Finder trainingButton(TrainingMode mode) => find.widgetWithText(ElevatedButton, mode.displayValue);
  Finder gameButton(PlayingMode mode) => find.widgetWithText(ElevatedButton, mode.displayValue);
  // a choice is shown by the highlight of its button (the pressed style)
  bool chosen(WidgetTester tester, Finder button) => tester.widgetList<ElevatedButton>(button)
      .any((candidate) => candidate.style?.backgroundColor?.resolve({}) == Colors.purple); // a button which is not shown is not chosen
  Finder startButton() => find.widgetWithText(ElevatedButton, textStartdialogStartButton);
  bool startEnabled(WidgetTester tester) => tester.widget<ElevatedButton>(startButton()).onPressed != null;

  testWidgets('Nothing is preselected without last choices', (tester) async {
    await pumpStartDialog(tester, [oneWayField('field')]);
    expect([chosen(tester, modeButton(StartMode.training)), chosen(tester, modeButton(StartMode.playing)), chosen(tester, modeButton(StartMode.learning))], [false, false, false]);
    expect([chosen(tester, trainingButton(TrainingMode.muchKnowledge)), chosen(tester, trainingButton(TrainingMode.someKnowledge)), chosen(tester, trainingButton(TrainingMode.littleToNoKnowledge))], [false, false, false]);
    expect([chosen(tester, gameButton(PlayingMode.match)), chosen(tester, gameButton(PlayingMode.race))], [false, false]);
    expect(startEnabled(tester), isFalse);

    await tester.tap(modeButton(StartMode.playing));
    await tester.pump();
    expect(chosen(tester, gameButton(PlayingMode.match)), isFalse);
    expect(startEnabled(tester), isFalse);
  });

  testWidgets('The last choices are preselected', (tester) async {
    appRuntimeData.lastValueSetting.setLastStartMode(StartMode.learning.name);
    appRuntimeData.lastValueSetting.setLastDirectionMode(DirectionMode.mixed.name);
    appRuntimeData.lastValueSetting.setLastTrainingMode(TrainingMode.littleToNoKnowledge.name);
    appRuntimeData.lastValueSetting.setLastPlayingMode(PlayingMode.race.name);
    await pumpStartDialog(tester, [oneWayField('field')]);
    expect([chosen(tester, modeButton(StartMode.training)), chosen(tester, modeButton(StartMode.playing)), chosen(tester, modeButton(StartMode.learning))], [false, false, true]);
    expect([chosen(tester, trainingButton(TrainingMode.muchKnowledge)), chosen(tester, trainingButton(TrainingMode.someKnowledge)), chosen(tester, trainingButton(TrainingMode.littleToNoKnowledge))], [false, false, true]);
    // the game type is shown with the game only
    await tester.tap(modeButton(StartMode.playing));
    await tester.pump();
    expect(chosen(tester, gameButton(PlayingMode.race)), isTrue);
    expect(startEnabled(tester), isTrue);
  });

  testWidgets('A knowledge area is played, Start needs a game type', (tester) async {
    await pumpStartDialog(tester, [oneWayField('field 1'), oneWayField('field 2')]);
    expect(modeButton(StartMode.playing), findsNothing); // no start mode is offered for an area
    expect(chosen(tester, gameButton(PlayingMode.race)), isFalse);
    expect(startEnabled(tester), isFalse);
  });

  testWidgets('A knowledge area preselects the last game type', (tester) async {
    appRuntimeData.lastValueSetting.setLastPlayingMode(PlayingMode.match.name);
    await pumpStartDialog(tester, [oneWayField('field 1'), oneWayField('field 2')]);
    expect(chosen(tester, gameButton(PlayingMode.match)), isTrue);
    expect(startEnabled(tester), isTrue);
  });

  testWidgets('The start page names the knowledge area and the chosen field or area', (tester) async {
    await pumpStartDialog(tester, [oneWayField('field')]);
    expect(find.text(textStartdialogTitle), findsOneWidget);
    expect(find.text('Area'), findsOneWidget);
    expect(find.textContaining('${textStartdialogFieldInfo}field - Value (4)', findRichText: true), findsOneWidget);
  });

  testWidgets('The start page of a knowledge area sums up the associations and fields', (tester) async {
    await pumpStartDialog(tester, [oneWayField('field 1'), oneWayField('field 2')]);
    expect(find.text('8 associations from 2 fields'), findsOneWidget);
  });

  testWidgets('Learning button asks for the current knowledge and enables Start', (tester) async {
    await pumpStartDialog(tester, [oneWayField('field')]);
    expect(modeButton(StartMode.learning), findsOneWidget);

    await tester.tap(modeButton(StartMode.learning));
    await tester.pump();
    expect(chosen(tester, modeButton(StartMode.learning)), isTrue);
    expect(find.text(textStartdialogKnowledgeQuestion), findsOneWidget);
    expect(startEnabled(tester), isFalse);

    await tester.tap(find.widgetWithText(ElevatedButton, TrainingMode.someKnowledge.displayValue));
    await tester.pump();
    expect(startEnabled(tester), isTrue);
  });

  testWidgets('Training, Game and Learning exclude each other', (tester) async {
    await pumpStartDialog(tester, [oneWayField('field')]);
    await tester.tap(modeButton(StartMode.learning));
    await tester.pump();
    await tester.tap(modeButton(StartMode.training));
    await tester.pump();
    expect([chosen(tester, modeButton(StartMode.training)), chosen(tester, modeButton(StartMode.playing)), chosen(tester, modeButton(StartMode.learning))], [true, false, false]);
    expect(find.text(textStartdialogKnowledgeQuestion), findsOneWidget);

    await tester.tap(modeButton(StartMode.playing));
    await tester.pump();
    expect([chosen(tester, modeButton(StartMode.training)), chosen(tester, modeButton(StartMode.playing)), chosen(tester, modeButton(StartMode.learning))], [false, true, false]);
    expect(find.text(textStartdialogKnowledgeQuestion), findsNothing);

    await tester.tap(modeButton(StartMode.learning));
    await tester.pump();
    expect([chosen(tester, modeButton(StartMode.training)), chosen(tester, modeButton(StartMode.playing)), chosen(tester, modeButton(StartMode.learning))], [false, false, true]);
    expect(find.text(textStartdialogKnowledgeQuestion), findsOneWidget);

    await tester.tap(modeButton(StartMode.learning));
    await tester.pump();
    expect(chosen(tester, modeButton(StartMode.learning)), isFalse);
    expect(startEnabled(tester), isFalse);
  });

  testWidgets('Learning is not offered for a knowledge area', (tester) async {
    await pumpStartDialog(tester, [oneWayField('field 1'), oneWayField('field 2')]);
    expect(modeButton(StartMode.learning), findsNothing);
    expect(modeButton(StartMode.training), findsNothing);
  });

  group('duration of a race and number of quests of a match', () {
    Finder directionButton(DirectionMode mode) => find.widgetWithText(ElevatedButton, mode.displayValue);
    // the inputs keep their value themselves: the value is read as it is shown
    String shownText(WidgetTester tester, Finder input) => tester.widgetList<RichText>(find.descendant(of: input, matching: find.byType(RichText)))
        .map((text) => text.text.toPlainText()).firstWhere((text) => RegExp(r'\d').hasMatch(text));
    int raceSeconds(WidgetTester tester) {
      var match = RegExp(r'^(?:(\d+)m)?\s*(?:(\d+)s)?$').firstMatch(shownText(tester, find.byType(DurationInput)).trim())!;
      return int.parse(match.group(1) ?? '0') * 60 + int.parse(match.group(2) ?? '0');
    }
    int matchQuests(WidgetTester tester) => int.parse(shownText(tester, find.byType(IntegerInput)));

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pump();
    }

    Future<void> chooseGame(WidgetTester tester, PlayingMode mode) async {
      await tap(tester, modeButton(StartMode.playing));
      await tap(tester, gameButton(mode));
    }

    testWidgets('the duration of a race is kept when another choice is clicked', (tester) async {
      await pumpStartDialog(tester, [twoWayField('field')]);
      await chooseGame(tester, PlayingMode.race);
      expect(raceSeconds(tester), 60);

      await tap(tester, find.text('++'));
      expect(raceSeconds(tester), 120);
      await tap(tester, directionButton(DirectionMode.mixed));
      expect(raceSeconds(tester), 120);

      await tap(tester, find.text('-'));
      expect(raceSeconds(tester), 120 - secondsStepToPlay);
      await tap(tester, directionButton(DirectionMode.backwards));
      await tap(tester, directionButton(DirectionMode.forwards));
      expect(raceSeconds(tester), 120 - secondsStepToPlay);
    });

    testWidgets('the number of quests of a match is kept when another choice is clicked', (tester) async {
      await pumpStartDialog(tester, [twoWayField('field')]);
      await chooseGame(tester, PlayingMode.match);
      expect(matchQuests(tester), 100);

      await tap(tester, find.text('++'));
      expect(matchQuests(tester), 110);
      await tap(tester, directionButton(DirectionMode.mixed));
      expect(matchQuests(tester), 110);

      await tap(tester, find.text('-'));
      await tap(tester, directionButton(DirectionMode.backwards));
      expect(matchQuests(tester), 109);
    });

    testWidgets('both are kept while the input is not shown, they are independent of each other', (tester) async {
      await pumpStartDialog(tester, [twoWayField('field')]);
      await chooseGame(tester, PlayingMode.race);
      await tap(tester, find.text('++'));
      await tap(tester, gameButton(PlayingMode.match));
      expect(find.byType(DurationInput), findsNothing);
      expect(matchQuests(tester), 100);
      await tap(tester, find.text('++'));

      await tap(tester, modeButton(StartMode.training));
      await tap(tester, modeButton(StartMode.playing));
      await tap(tester, gameButton(PlayingMode.race));
      expect(raceSeconds(tester), 120);
      await tap(tester, gameButton(PlayingMode.match));
      expect(matchQuests(tester), 110);
    });

    testWidgets('the last values are the start values', (tester) async {
      appRuntimeData.lastValueSetting.setLastNumberOfSecondsToPlayInRace('95');
      appRuntimeData.lastValueSetting.setLastNumberOfQuestsToPlayInMatch('42');
      await pumpStartDialog(tester, [twoWayField('field')]);
      await chooseGame(tester, PlayingMode.race);
      expect(raceSeconds(tester), 95);
      await tap(tester, gameButton(PlayingMode.match));
      expect(matchQuests(tester), 42);
    });
  });

  group('start', () {
    ExecConfig startedConfig(WidgetTester tester) => tester.widget<AssTraExecutionView>(find.byType(AssTraExecutionView)).session.execConfig;

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pump();
    }

    Future<void> pressStart(WidgetTester tester) async {
      await tester.tap(startButton());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1)); // the page is shown
    }

    testWidgets('a match is played with the chosen number of quests, which is saved as the last one', (tester) async {
      var field = twoWayField('field');
      appRuntimeData = runtimeWith([field]);
      await pumpStartDialog(tester, [field]);
      await tap(tester, modeButton(StartMode.playing));
      await tap(tester, find.widgetWithText(ElevatedButton, PlayingMode.match.displayValue));
      await tap(tester, find.widgetWithText(ElevatedButton, DirectionMode.mixed.displayValue));
      await tap(tester, find.text('++'));
      await tap(tester, find.text('-'));
      await pressStart(tester);

      var config = startedConfig(tester) as PlayingConfig;
      expect(config.playingMode, PlayingMode.match);
      expect(config.directionMode, DirectionMode.mixed);
      expect((config as MatchConfig).quests, 109);
      var last = appRuntimeData.lastValueSetting;
      expect(last.getLastNumberOfQuestsToPlayInMatch(), 109);
      expect([last.getLastStartMode(), last.getLastPlayingMode(), last.getLastDirectionMode()],
             [StartMode.playing.name, PlayingMode.match.name, DirectionMode.mixed.name]);
    });

    testWidgets('a race is played with the chosen duration, which is saved as the last one', (tester) async {
      var field = oneWayField('field');
      appRuntimeData = runtimeWith([field]);
      await pumpStartDialog(tester, [field]);
      await tap(tester, modeButton(StartMode.playing));
      await tap(tester, find.widgetWithText(ElevatedButton, PlayingMode.race.displayValue));
      await tap(tester, find.text('++'));
      await tap(tester, find.text('+'));
      await pressStart(tester);

      var config = startedConfig(tester) as PlayingConfig;
      expect(config.playingMode, PlayingMode.race);
      expect((config as RaceConfig).seconds, 60 + 60 + secondsStepToPlay);
      expect(appRuntimeData.lastValueSetting.getLastNumberOfSecondsToPlayInRace(), 60 + 60 + secondsStepToPlay);
      // the countdown of the race stops with the page
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('training starts with the chosen knowledge, the choices are saved, a group which was not offered keeps its last one', (tester) async {
      var field = oneWayField('field');
      appRuntimeData = runtimeWith([field]);
      appRuntimeData.lastValueSetting.setLastDirectionMode(DirectionMode.mixed.name);
      await pumpStartDialog(tester, [field]);
      await tap(tester, modeButton(StartMode.training));
      await tap(tester, find.widgetWithText(ElevatedButton, TrainingMode.someKnowledge.displayValue));
      await pressStart(tester);

      var config = startedConfig(tester) as TrainingConfig;
      expect(config.trainingMode, TrainingMode.someKnowledge);
      expect(config.directionMode, DirectionMode.forwards); // a one way field has no other direction
      var last = appRuntimeData.lastValueSetting;
      expect([last.getLastStartMode(), last.getLastTrainingMode()], [StartMode.training.name, TrainingMode.someKnowledge.name]);
      expect(last.getLastDirectionMode(), DirectionMode.mixed.name);
    });

    testWidgets('learning starts as learning', (tester) async {
      var field = oneWayField('field');
      appRuntimeData = runtimeWith([field]);
      await pumpStartDialog(tester, [field]);
      await tap(tester, modeButton(StartMode.learning));
      await tap(tester, find.widgetWithText(ElevatedButton, TrainingMode.muchKnowledge.displayValue));
      await pressStart(tester);

      expect(startedConfig(tester), isA<LearningConfig>());
      expect(appRuntimeData.lastValueSetting.getLastStartMode(), StartMode.learning.name);
    });
  });
}
