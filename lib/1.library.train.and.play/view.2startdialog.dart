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

/// the value with the name, null if there is none (e.g. [AppLastValueSetting.noChoice])
T? _valueNamed<T extends Enum>(List<T> values, String name) {
  for (var value in values) {
    if (value.name == name) return value;
  }
  return null;
}

class AssTraStartDialog extends StatefulWidget {
  final List<KnowledgeField> knowledgeFields;
  /// the knowledge fields are reduced to the recent errors
  final bool recentErrorsMode;

  const AssTraStartDialog( {required this.knowledgeFields, this.recentErrorsMode = false, super.key});

  @override
  State<AssTraStartDialog> createState() => _AssTraStartDialogState();

  bool isAreaMode() {
    return knowledgeFields.length > 1;
  }
}

class _AssTraStartDialogState extends State<AssTraStartDialog>{
  // The choices of the user, one per group: null while nothing is chosen in the group.
  // Choosing the chosen one again takes it back.
  StartMode? startMode;
  DirectionMode? directionMode;
  TrainingMode? trainingMode;
  PlayingMode? playingMode;

  // the inputs are built again with every click in the dialog, so the values chosen are kept here
  late int secondsInRace;
  late int questsInMatch;

  @override
  void initState() {
    super.initState();
    secondsInRace = appRuntimeData.lastValueSetting.getLastNumberOfSecondsToPlayInRace();
    questsInMatch = appRuntimeData.lastValueSetting.getLastNumberOfQuestsToPlayInMatch();
    presetLastChoices();
  }

  /// The last choices are preselected, a group without a last choice (new installation) stays empty.
  /// An area is always played, so its start mode is not a choice.
  void presetLastChoices() {
    var last = appRuntimeData.lastValueSetting;
    startMode = isAreaMode() ? StartMode.playing : _valueNamed(StartMode.values, last.getLastStartMode());
    directionMode = _valueNamed(DirectionMode.values, last.getLastDirectionMode());
    trainingMode = _valueNamed(TrainingMode.values, last.getLastTrainingMode());
    playingMode = _valueNamed(PlayingMode.values, last.getLastPlayingMode());
  }

  bool isAreaMode() => widget.isAreaMode();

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
                            onPressed: () { onPressStartMode(StartMode.learning); },
                            style: startMode == StartMode.learning ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(StartMode.learning.displayValue)),
                        const SizedBox(width: 25),
                        ElevatedButton(
                            onPressed: () { onPressStartMode(StartMode.training); },
                            style: startMode == StartMode.training ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(StartMode.training.displayValue)),
                        const SizedBox(width: 25),
                        ElevatedButton(
                            onPressed: () { onPressStartMode(StartMode.playing); },
                            style: startMode == StartMode.playing ? pressedButtonStyle : neutralButtonStyle,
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
                        ElevatedButton(onPressed: () { onPressDirectionMode(DirectionMode.forwards); },
                            style: directionMode == DirectionMode.forwards ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(DirectionMode.forwards.displayValue)),
                        const SizedBox(width: 25),
                        ElevatedButton(onPressed: () { onPressDirectionMode(DirectionMode.backwards); },
                            style: directionMode == DirectionMode.backwards ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(DirectionMode.backwards.displayValue)),
                        const SizedBox(width: 25),
                        ElevatedButton(onPressed: () { onPressDirectionMode(DirectionMode.mixed); },
                            style: directionMode == DirectionMode.mixed ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(DirectionMode.mixed.displayValue)),
                      ]
                  ))),

                  // third choice a
                  Visibility(visible: showKnowledgeChoice, child: const SizedBox(height: 30)),
                  Visibility(visible: showKnowledgeChoice, child: Row( children: <Widget>[
                    const Align(
                        alignment: Alignment.topLeft,
                        child: Text(textStartdialogKnowledgeQuestion, overflow: TextOverflow.ellipsis, style: standardTextStyle)
                    ),
                    IconButton(onPressed: () => AssTraDialogUtil.showInfoBox(context, textStartdialogKnowledgeText, currentKnowledgeText),
                        icon: const Icon(infoIcon, color: infoIconColor))
                  ])),
                  Visibility(visible: showKnowledgeChoice, child: const SizedBox(height: 10)),
                  Visibility(visible: showKnowledgeChoice, child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row (
                        children: <Widget>[
                          ElevatedButton(onPressed: () { onPressTrainingMode(TrainingMode.muchKnowledge); },
                              style: trainingMode == TrainingMode.muchKnowledge ? pressedButtonStyle : neutralButtonStyle,
                              child: Text(TrainingMode.muchKnowledge.displayValue)),
                          const SizedBox(width: 25),
                          ElevatedButton(onPressed: () { onPressTrainingMode(TrainingMode.someKnowledge); },
                              style: trainingMode == TrainingMode.someKnowledge ? pressedButtonStyle : neutralButtonStyle,
                              child: Text(TrainingMode.someKnowledge.displayValue)),
                          const SizedBox(width: 25),
                          ElevatedButton(onPressed: () { onPressTrainingMode(TrainingMode.littleToNoKnowledge); },
                              style: trainingMode == TrainingMode.littleToNoKnowledge ? pressedButtonStyle : neutralButtonStyle,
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
                        ElevatedButton(onPressed: () { onPressPlayingMode(PlayingMode.match); },
                            style: playingMode == PlayingMode.match ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(PlayingMode.match.displayValue)),
                        const SizedBox(width: 25),
                        ElevatedButton(onPressed: () { onPressPlayingMode(PlayingMode.race); },
                            style: playingMode == PlayingMode.race ? pressedButtonStyle : neutralButtonStyle,
                            child: Text(PlayingMode.race.displayValue)),
                      ]
                  )),

                  // fourth choice a
                  Visibility(visible: matchChosen, child: const SizedBox(height: 30)),
                  Visibility(visible: matchChosen,
                             child: const Align(
                                alignment: Alignment.topLeft,
                                child: Text(textStartdialogQuestNumberQuestions, style: standardTextStyle)
                             )
                  ),
                  Visibility(visible: matchChosen,
                             child: const SizedBox(height: 10)
                  ),
                  Visibility(visible: matchChosen,
                             child: IntegerInput(initValue: questsInMatch, magnitude: 3, buttonColor: Theme.of(context).colorScheme.secondary,
                                                 minValue: 1, maxValue: maxQuestToPlayAllowed,
                                                 onChanged: (value) { questsInMatch = value; })
                  ),

                  // fourth choice b
                  Visibility(visible: raceChosen, child: const SizedBox(height: 30)),
                  Visibility(visible: raceChosen,
                      child: const Align(
                          alignment: Alignment.topLeft,
                          child: Text(textStartdialogMinutesNumberQuestions, style: standardTextStyle)
                      )
                  ),
                  Visibility(visible: raceChosen,
                      child: const SizedBox(height: 10)
                  ),
                  Visibility(visible: raceChosen,
                      child: DurationInput(initSeconds: secondsInRace, buttonColor: Theme.of(context).colorScheme.secondary,
                                           minSeconds: minSecondsToPlayAllowed, maxSeconds: maxSecondsToPlayAllowed,
                                           onChanged: (seconds) { secondsInRace = seconds; })
                  ),

                  // Bottom Line
                  const SizedBox(height: 30),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: ElevatedButton(onPressed: choicesComplete ? onPressStart : null,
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

  bool get matchChosen => startMode == StartMode.playing && playingMode == PlayingMode.match;

  bool get raceChosen => startMode == StartMode.playing && playingMode == PlayingMode.race;

  bool showGameChoice() => startMode == StartMode.playing || widget.isAreaMode();

  // learning asks for the current knowledge just like training does
  bool get showKnowledgeChoice => startMode == StartMode.training || startMode == StartMode.learning;

  void onPressStartMode(StartMode mode) {
    setState(() => startMode = startMode == mode ? null : mode);
  }

  void onPressDirectionMode(DirectionMode mode) {
    setState(() => directionMode = directionMode == mode ? null : mode);
  }

  void onPressTrainingMode(TrainingMode mode) {
    setState(() => trainingMode = trainingMode == mode ? null : mode);
  }

  void onPressPlayingMode(PlayingMode mode) {
    setState(() => playingMode = playingMode == mode ? null : mode);
  }

  /// Start needs a choice in each group which is offered: the start mode, the game type or the knowledge,
  /// and the direction if the area has no one way field.
  bool get choicesComplete {
    if (startMode == null) return false;
    if (startMode == StartMode.playing) {
      if (playingMode != PlayingMode.match && playingMode != PlayingMode.race) return false;
    } else {
      if (trainingMode == null) return false;
    }

    if (! doesAreaContainOneWayField() && directionMode == null) return false;
    return true;
  }

  /// one way fields are asked forwards only; if the direction is not offered, mixed
  DirectionMode effectiveDirection() {
    if (doesAreaContainOneWayField()) return DirectionMode.forwards;
    return directionMode ?? DirectionMode.mixed;
  }

  void onPressStart() {
    DirectionMode direction = effectiveDirection();
    ExecConfig execConfig;

    if (startMode == StartMode.playing) {
      PlayingMode mode = playingMode ?? PlayingMode.race;
      int duration = mode == PlayingMode.match ? questsInMatch : secondsInRace;
      execConfig = PlayingConfig(direction, mode, duration);
    } else {
      TrainingMode training = trainingMode ?? TrainingMode.littleToNoKnowledge;
      execConfig = startMode == StartMode.learning ? LearningConfig(direction, training)
                                                   : TrainingConfig(direction, training);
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
      last.setLastStartMode((startMode ?? StartMode.training).name);
    }
    if (! doesAreaContainOneWayField()) {
      last.setLastDirectionMode(effectiveDirection().name);
    }
    if (startMode == StartMode.playing) {
      last.setLastPlayingMode((playingMode ?? PlayingMode.race).name);
    } else {
      last.setLastTrainingMode((trainingMode ?? TrainingMode.littleToNoKnowledge).name);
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
