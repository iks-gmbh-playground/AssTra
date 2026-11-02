import 'package:asstra/1.library.train.and.play/texts/text.library.dart';
import 'package:asstra/1.library.train.and.play/texts/text.startdialog.dart';
import 'package:asstra/1.library.train.and.play/view.3execution.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/common/widgets/duration_input.dart';
import 'package:asstra/common/widgets/integer_input.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import '../2.manage.knowledge.base/do.manage.knowledge.base.dart';
import '../common/widgets/asstra_app_bar.dart';
import 'do.execution.dart';
import 'do.train_and_play.dart';

class AssTraStartDialog extends StatefulWidget {
  final List<KnowledgeField> knowledgeFields;
  /// the knowledge fields are reduced to the recent errors
  final bool recentErrorsMode;
  var trainingButtonPressed = false;
  var playingButtonPressed = false;
  var learningButtonPressed = false;
  var forwardButtonPressed = false;
  var backwardButtonPressed = false;
  var mixedButtonPressed = false;
  var muchButtonPressed = false;
  var someButtonPressed = false;
  var littleButtonPressed = false;
  var matchButtonPressed = false;
  var raceButtonPressed = false;
  var choicesComplete = false;

  AssTraStartDialog( {required this.knowledgeFields, this.recentErrorsMode = false, super.key}) {
    presetLastChoices();
  }

  /// The last choices are preselected, a group without a last choice (new installation) stays empty.
  /// An area is always played, so its start mode is not a choice.
  void presetLastChoices() {
    var last = appRuntimeData.lastValueSetting;
    if (isAreaMode()) {
      playingButtonPressed = true;
    } else {
      var startMode = last.getLastStartMode();
      trainingButtonPressed = startMode == StartMode.training.name;
      playingButtonPressed = startMode == StartMode.playing.name;
      learningButtonPressed = startMode == StartMode.learning.name;
    }

    var directionMode = last.getLastDirectionMode();
    forwardButtonPressed = directionMode == DirectionMode.forwards.name;
    backwardButtonPressed = directionMode == DirectionMode.backwards.name;
    mixedButtonPressed = directionMode == DirectionMode.mixed.name;

    var trainingMode = last.getLastTrainingMode();
    muchButtonPressed = trainingMode == TrainingMode.muchKnowledge.name;
    someButtonPressed = trainingMode == TrainingMode.someKnowledge.name;
    littleButtonPressed = trainingMode == TrainingMode.littleToNoKnowledge.name;

    var playingMode = last.getLastPlayingMode();
    matchButtonPressed = playingMode == PlayingMode.match.name;
    raceButtonPressed = playingMode == PlayingMode.race.name;
  }

  @override
  State<AssTraStartDialog> createState() => _AssTraStartDialogState();

  bool isAreaMode() {
    return knowledgeFields.length > 1;
  }
}

class _AssTraStartDialogState extends State<AssTraStartDialog>{
  _AssTraStartDialogState();

  // the inputs are built again with every click in the dialog, so the values chosen are kept here
  late int secondsInRace;
  late int questsInMatch;

  @override
  void initState() {
    super.initState();
    secondsInRace = appRuntimeData.lastValueSetting.getLastNumberOfSecondsToPlayInRace();
    questsInMatch = appRuntimeData.lastValueSetting.getLastNumberOfQuestsToPlayInMatch();
    widget.choicesComplete = areChoicesComplete();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: const AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: true),
        body: getInternalScaffold()
    );
  }

  /// the associations of the knowledge field, in recent errors mode its recent errors (one per key and direction)
  int countAssociations(KnowledgeField knowledgeField) {
    if (widget.recentErrorsMode) return appRuntimeData.getRecentErrors(knowledgeField.id).length;
    return knowledgeField.keyValuePairs.length;
  }

  Scaffold getInternalScaffold() {
    var firstField = widget.knowledgeFields.elementAt(0);
    String areaName = widget.recentErrorsMode ? textLibraryRecentErrorsArea : firstField.knowledgeArea;
    bool isTwoWay = firstField.type == KnowledgeFieldType.twoWay.name;

    if (widget.isAreaMode()) {
      isTwoWay = ! doesAreaContainOneWayField();
    }

    var selectionInfoStyle = standardTextStyle.copyWith(color: Colors.black);
    Widget selectionInfo;
    if (widget.isAreaMode()) {
      int numberOfAssociations = widget.knowledgeFields.map(countAssociations).fold(0, (a, b) => a + b);
      selectionInfo = Text(textStartdialogAreaInfo.replaceFirst('<X>', numberOfAssociations.toString())
                                                  .replaceFirst('<Y>', widget.knowledgeFields.length.toString()),
                           style: selectionInfoStyle);
    } else {
      selectionInfo = Text.rich(TextSpan(style: selectionInfoStyle, children: [
        const TextSpan(text: textStartdialogFieldInfo),
        TextSpan(text: firstField.getName(), style: const TextStyle(fontWeight: FontWeight.bold)),
        TextSpan(text: ' (${countAssociations(firstField)})')
      ]));
    }

    String currentKnowledgeText = textStartdialogInfoCurrentKnowledge.replaceFirst('x1', appRuntimeData.appConfigData.getNumberOfSubgroupsForMuchKnowledge().toString())
                                                          .replaceFirst('x2', appRuntimeData.appConfigData.getNumberOfSubgroupsForSomeKnowledge().toString())
                                                          .replaceFirst('x3', appRuntimeData.appConfigData.getNumberOfSubgroupsForLittleKnowledge().toString());
    return Scaffold(
        appBar: AssTraAppBar(mainTitle: '', subTitle: textStartdialogTitle, subTitleSubLine: areaName, withFlowControlIcon: false),
        body: Align(
          alignment: Alignment.topLeft,
          child: Padding(padding: const EdgeInsets.all(15),
            child: SingleChildScrollView(child: Column(
                children: <Widget>[
                  // knowledge field or area chosen, scrollable if too long for the screen
                  Align(alignment: Alignment.topLeft, child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: selectionInfo)),
                  const SizedBox(height: 5),

                    Visibility(visible: ! widget.isAreaMode(), child: Row(children: <Widget>[
                      // first choice
                      const Align(
                          alignment: Alignment.topLeft,
                          child: Text(textStartdialogStartModeQuestion, style: standardTextStyle)
                      ),
                      IconButton(onPressed: () => AssTraDialogUtil.showInfoBox(context, textStartdialogStartModeText, textStartdialogInfoStartMode),
                          icon: const Icon(infoIcon, color: infoIconColor))
                  ])),

                  Visibility(visible: ! widget.isAreaMode(), child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row (
                      children: <Widget>[
                        ElevatedButton(
                            onPressed: () { onPressStartMode(StartMode.learning.name); },
                            style: widget.learningButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(StartMode.learning.displayValue)),
                        const SizedBox(width: 25),
                        ElevatedButton(
                            onPressed: () { onPressStartMode(StartMode.training.name); },
                            style: widget.trainingButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(StartMode.training.displayValue)),
                        const SizedBox(width: 25),
                        ElevatedButton(
                            onPressed: () { onPressStartMode(StartMode.playing.name); },
                            style: widget.playingButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(StartMode.playing.displayValue)),
                      ]
                  ))),

                  // second choice
                  Visibility(visible: isTwoWay ? true : false, child: const SizedBox(height: 30)),
                  Visibility(visible: isTwoWay ? true : false, child: Row( children: <Widget>[
                    const Align(
                        alignment: Alignment.topLeft,
                        child: Text(textStartdialogDirectionQuestion, style: standardTextStyle)
                    ),
                    IconButton(onPressed: () => AssTraDialogUtil.showInfoBox(context, textStartdialogDirectionText, textStartdialogInfoDirectionTypes),
                        icon: const Icon(infoIcon, color: infoIconColor))
                  ])),
                  Visibility(visible: isTwoWay ? true : false, child: const SizedBox(height: 10)),
                  Visibility(visible: isTwoWay ? true : false, child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row (
                      children: <Widget>[
                        ElevatedButton(onPressed: () { onPressDirectionMode(DirectionMode.forwards.name); },
                            style: widget.forwardButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(DirectionMode.forwards.displayValue)),
                        const SizedBox(width: 25),
                        ElevatedButton(onPressed: () { onPressDirectionMode(DirectionMode.backwards.name); },
                            style: widget.backwardButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(DirectionMode.backwards.displayValue)),
                        const SizedBox(width: 25),
                        ElevatedButton(onPressed: () { onPressDirectionMode(DirectionMode.mixed.name); },
                            style: widget.mixedButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(DirectionMode.mixed.displayValue)),
                      ]
                  ))),

                  // third choice a
                  Visibility(visible: showKnowledgeChoice(), child: const SizedBox(height: 30)),
                  Visibility(visible: showKnowledgeChoice(), child: Row( children: <Widget>[
                    const Align(
                        alignment: Alignment.topLeft,
                        child: Text(textStartdialogKnowledgeQuestion, overflow: TextOverflow.ellipsis, style: standardTextStyle)
                    ),
                    IconButton(onPressed: () => AssTraDialogUtil.showInfoBox(context, textStartdialogKnowledgeText, currentKnowledgeText),
                        icon: const Icon(infoIcon, color: infoIconColor))
                  ])),
                  Visibility(visible: showKnowledgeChoice(), child: const SizedBox(height: 10)),
                  Visibility(visible: showKnowledgeChoice(), child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row (
                        children: <Widget>[
                          ElevatedButton(onPressed: () { onPressTrainingMode(TrainingMode.muchKnowledge.name); },
                              style: widget.muchButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                              child: Text(TrainingMode.muchKnowledge.displayValue)),
                          const SizedBox(width: 25),
                          ElevatedButton(onPressed: () { onPressTrainingMode(TrainingMode.someKnowledge.name); },
                              style: widget.someButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                              child: Text(TrainingMode.someKnowledge.displayValue)),
                          const SizedBox(width: 25),
                          ElevatedButton(onPressed: () { onPressTrainingMode(TrainingMode.littleToNoKnowledge.name); },
                              style: widget.littleButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                              child: Text(TrainingMode.littleToNoKnowledge.displayValue)),
                        ]
                  ))),

                  // third choice b
                  Visibility(visible: showGameChoice(), child: const SizedBox(height: 30)),
                  Visibility(visible: showGameChoice(), child: Align(
                      alignment: Alignment.topLeft,
                      child: Row(children: <Widget>[const Text(textStartdialogGameTypeQuestion, style: standardTextStyle),
                        IconButton(onPressed: () => AssTraDialogUtil.showInfoBox(context, textStartdialogGameTypeText, textStartdialogInfoGameType),
                            icon: const Icon(infoIcon, color: infoIconColor))
                      ])
                  )),
                  Visibility(visible: showGameChoice(), child: const SizedBox(height: 10)),
                  Visibility(visible: showGameChoice(), child: Row (
                      children: <Widget>[
                        ElevatedButton(onPressed: () { onPressPlayingMode(PlayingMode.match.name); },
                            style: widget.matchButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(PlayingMode.match.displayValue)),
                        const SizedBox(width: 25),
                        ElevatedButton(onPressed: () { onPressPlayingMode(PlayingMode.race.name); },
                            style: widget.raceButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(PlayingMode.race.displayValue)),
                      ]
                  )),

                  // fourth choice a
                  Visibility(visible: widget.matchButtonPressed && widget.playingButtonPressed ? true : false, child: const SizedBox(height: 30)),
                  Visibility(visible: widget.matchButtonPressed && widget.playingButtonPressed ? true : false,
                             child: const Align(
                                alignment: Alignment.topLeft,
                                child: Text(textStartdialogQuestNumberQuestions, style: standardTextStyle)
                             )
                  ),
                  Visibility(visible: widget.matchButtonPressed && widget.playingButtonPressed ? true : false,
                             child: const SizedBox(height: 10)
                  ),
                  Visibility(visible: widget.matchButtonPressed && widget.playingButtonPressed ? true : false,
                             child: IntegerInput(initValue: questsInMatch, magnitude: 3, buttonColor: Theme.of(context).colorScheme.secondary,
                                                 minValue: 1, maxValue: maxQuestToPlayAllowed,
                                                 onChanged: (value) => questsInMatch = value)
                  ),

                  // fourth choice b
                  Visibility(visible: widget.raceButtonPressed && widget.playingButtonPressed ? true : false, child: const SizedBox(height: 30)),
                  Visibility(visible: widget.raceButtonPressed && widget.playingButtonPressed ? true : false,
                      child: const Align(
                          alignment: Alignment.topLeft,
                          child: Text(textStartdialogMinutesNumberQuestions, style: standardTextStyle)
                      )
                  ),
                  Visibility(visible: widget.raceButtonPressed && widget.playingButtonPressed ? true : false,
                      child: const SizedBox(height: 10)
                  ),
                  Visibility(visible: widget.raceButtonPressed && widget.playingButtonPressed ? true : false,
                      child: DurationInput(initSeconds: secondsInRace, buttonColor: Theme.of(context).colorScheme.secondary,
                                           minSeconds: minSecondsToPlayAllowed, maxSeconds: maxSecondsToPlayAllowed,
                                           onChanged: (seconds) => secondsInRace = seconds)
                  ),

                  // Bottom Line
                  const SizedBox(height: 30),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: ElevatedButton(onPressed: widget.choicesComplete ? onPressStart : null,
                        style: okButtonStyle,
                        child: const Text(textStartdialogStartButton)
                    ),
                  )
                ]
            )),
          ),
        )
    );
  }

  bool showGameChoice() => widget.playingButtonPressed || widget.isAreaMode() ? true : false;

  // learning asks for the current knowledge just like training does
  bool showKnowledgeChoice() => widget.trainingButtonPressed || widget.learningButtonPressed;

  void onPressStartMode(String buttonName) {
    if (buttonName == StartMode.training.name) {
      widget.trainingButtonPressed = ! widget.trainingButtonPressed;
      widget.playingButtonPressed = false;
      widget.learningButtonPressed = false;
    }
    if (buttonName == StartMode.playing.name) {
      widget.playingButtonPressed = ! widget.playingButtonPressed;
      widget.trainingButtonPressed = false;
      widget.learningButtonPressed = false;
    }
    if (buttonName == StartMode.learning.name) {
      widget.learningButtonPressed = ! widget.learningButtonPressed;
      widget.trainingButtonPressed = false;
      widget.playingButtonPressed = false;
    }
    setState(() {});
    widget.choicesComplete = areChoicesComplete();
  }

  void onPressDirectionMode(String buttonName) {
    if (buttonName == DirectionMode.forwards.name) {
      widget.forwardButtonPressed = ! widget.forwardButtonPressed;
      if (widget.forwardButtonPressed) {
        widget.backwardButtonPressed = false;
        widget.mixedButtonPressed = false;
      }
    }
    if (buttonName == DirectionMode.backwards.name) {
      widget.backwardButtonPressed = ! widget.backwardButtonPressed;
      if (widget.backwardButtonPressed) {
        widget.forwardButtonPressed = false;
        widget.mixedButtonPressed = false;
      }
    }
    if (buttonName == DirectionMode.mixed.name) {
      widget.mixedButtonPressed = ! widget.mixedButtonPressed;
      if (widget.mixedButtonPressed) {
        widget.forwardButtonPressed = false;
        widget.backwardButtonPressed = false;
      }
    }
    setState(() {});
    widget.choicesComplete = areChoicesComplete();
  }

  void onPressTrainingMode(String buttonName) {
    if (buttonName == TrainingMode.muchKnowledge.name) {
      widget.muchButtonPressed = ! widget.muchButtonPressed;
      if (widget.muchButtonPressed) {
        widget.someButtonPressed = false;
        widget.littleButtonPressed = false;
      }
    }
    if (buttonName == TrainingMode.someKnowledge.name) {
      widget.someButtonPressed = ! widget.someButtonPressed;
      if (widget.someButtonPressed) {
        widget.muchButtonPressed = false;
        widget.littleButtonPressed = false;
      }
    }
    if (buttonName == TrainingMode.littleToNoKnowledge.name) {
      widget.littleButtonPressed = ! widget.littleButtonPressed;
      if (widget.littleButtonPressed) {
        widget.muchButtonPressed = false;
        widget.someButtonPressed = false;
      }
    }
    setState(() {});
    widget.choicesComplete = areChoicesComplete();
  }

  void onPressPlayingMode(String buttonName) {
    if (buttonName == PlayingMode.race.name) {
      widget.raceButtonPressed = ! widget.raceButtonPressed;
      if (widget.raceButtonPressed) widget.matchButtonPressed = false;
    }
    if (buttonName == PlayingMode.match.name) {
      widget.matchButtonPressed = ! widget.matchButtonPressed;
      if (widget.matchButtonPressed) widget.raceButtonPressed = false;
    }
    setState(() {});
    widget.choicesComplete = areChoicesComplete();
  }

  bool areChoicesComplete() {
    if (! widget.playingButtonPressed && ! showKnowledgeChoice()) return false;
    if (widget.playingButtonPressed) {
      if (! widget.raceButtonPressed && ! widget.matchButtonPressed) return false;
    } else {
      if (! widget.muchButtonPressed && ! widget.someButtonPressed && ! widget.littleButtonPressed) return false;
    }

    if (! doesAreaContainOneWayField()) {
      if (! widget.forwardButtonPressed && ! widget.backwardButtonPressed && ! widget.mixedButtonPressed) return false;
    }
    return true;
  }

  void onPressStart() {
    ExecConfig execConfig;
    DirectionMode directionMode;

    if (widget.forwardButtonPressed || doesAreaContainOneWayField()) {
      directionMode = DirectionMode.forwards;
    } else if (widget.backwardButtonPressed) {
      directionMode = DirectionMode.backwards;
    } else {
      directionMode = DirectionMode.mixed;
    }

    if (widget.playingButtonPressed) {
      PlayingMode playingMode;
      int duration = -1;
      if (widget.matchButtonPressed) {
        playingMode = PlayingMode.match;
        duration = questsInMatch;
      } else {
        playingMode = PlayingMode.race;
        duration = secondsInRace;
      }
      execConfig = PlayingConfig(directionMode, playingMode, duration);
    } else {
      TrainingMode trainingMode;
      if (widget.muchButtonPressed) {
        trainingMode = TrainingMode.muchKnowledge;
      } else if (widget.someButtonPressed) {
        trainingMode = TrainingMode.someKnowledge;
      } else {
        trainingMode = TrainingMode.littleToNoKnowledge;
      }
      execConfig = widget.learningButtonPressed ? LearningConfig(directionMode, trainingMode)
                                                : TrainingConfig(directionMode, trainingMode);
    }

    updateLastSettings();

    var session = ExecutionSession(appRuntimeData, knowledgeFields: widget.knowledgeFields, execConfig: execConfig,
                                   recentErrorsMode: widget.recentErrorsMode);
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (context) => AssTraExecutionView(session: session)),
    );
  }

  void updateLastUsageOrder() {
    if (widget.knowledgeFields.length == 1 && ! widget.recentErrorsMode) {
      var knowledgeField = widget.knowledgeFields.elementAt(0);

      var list = appRuntimeData.lastValueSetting.getLastKnowledgeUsageOrderAsList();
      if (list.contains(knowledgeField.id)) {
        list.remove(knowledgeField.id);
      }
      String order = knowledgeField.id + toListSeparator + AssTraStringUtil.listToString(list, toListSeparator);
      appRuntimeData.lastValueSetting.setLastKnowledgeUsageOrder(order);
    }
  }

  bool doesAreaContainOneWayField() {
    return widget.knowledgeFields.map((kf) => kf.type).contains(KnowledgeFieldType.oneWay.name);
  }

  /// Only the groups which were offered are stored, the others keep their last choice.
  void updateLastChoices() {
    var last = appRuntimeData.lastValueSetting;
    if (! widget.isAreaMode()) {
      last.setLastStartMode(widget.learningButtonPressed ? StartMode.learning.name
          : widget.playingButtonPressed ? StartMode.playing.name : StartMode.training.name);
    }
    if (! doesAreaContainOneWayField()) {
      last.setLastDirectionMode(widget.forwardButtonPressed ? DirectionMode.forwards.name
          : widget.backwardButtonPressed ? DirectionMode.backwards.name : DirectionMode.mixed.name);
    }
    if (widget.playingButtonPressed) {
      last.setLastPlayingMode(widget.matchButtonPressed ? PlayingMode.match.name : PlayingMode.race.name);
    } else {
      last.setLastTrainingMode(widget.muchButtonPressed ? TrainingMode.muchKnowledge.name
          : widget.someButtonPressed ? TrainingMode.someKnowledge.name : TrainingMode.littleToNoKnowledge.name);
    }
  }

  void updateLastSettings() {
    updateLastChoices();
    updateLastUsageOrder();
    appRuntimeData.lastValueSetting.setLastNumberOfSecondsToPlayInRace(secondsInRace.toString());
    appRuntimeData.lastValueSetting.setLastNumberOfQuestsToPlayInMatch(questsInMatch.toString());
    AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.saveLastValueSetting(appRuntimeData.lastValueSetting));
  }


}
