import 'dart:async';
import 'dart:math';

import 'package:asstra/1.library.train.and.play/texts/text.execution.dart';
import 'package:asstra/1.library.train.and.play/texts/text.startdialog.dart';
import 'package:asstra/1.library.train.and.play/view.4results.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/main.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import '../2.manage.knowledge.base/do.manage.knowledge.base.dart';
import '../3.endless.quiz/do.endlessquiz.dart';
import '../3.endless.quiz/view.quizExecution.dart';
import '../common/utils/asstra.util.dialog.dart';
import '../common/widgets/AssTraAppBar.dart';
import '../do.main.dart';
import 'do.train_and_play.dart';

const double kAnswerButtonHeightDivisor = 10;
const double kAnswerFontSize = 22; // same as the question headline
const double kAnswerLineHeight = 1.1;
const double kAnswerButtonVerticalReserve = 16; // padding + widest border (8) on both sides
const double kAnswerButtonGapDivisor = 40;
const double kLearningButtonWidth = 140; // two buttons still fit next to each other on a 360 dp wide screen
const double kLearningButtonHeight = 64;
const int kMaxAnswerLines = 3;
const int kMaxQuestionLines = 5;
const double kQuestionFontSize = 22; // as in AssTraStringUtil.markdownStringToSizedText22
const String kTruncPrefix = '<<';
const String kTruncSuffix = '...>>';

class AssTraExecutionView extends StatefulWidget {
  final List<KnowledgeField> knowledgeFields;
  final ExecConfig execConfig;
  final random = Random();
  final Map<String,String> keyValueActiveSubgroup = {};
  final Map<String,String> keyValuePassiveSubgroup = {};
  final Map<String,int> wrongAnswered = {};
  final Map<String, int> keysNumberCorrectlyAnsweredInSequence = {};
  final Map<String, bool> keysNumberCorrectlyAnsweredDirection = {};
  final List<String> learnedAssociationKeysThisSession = List.empty(growable: true);
  /// keys learned in this execution per direction, also in recent errors mode where nothing is saved
  final Set<String> learnedForwardsThisSession = {};
  final Set<String> learnedBackwardsThisSession = {};
  final List<WrongAssociation> wrongAssociationsThisSession = List.empty(growable: true);
  /// knowledge field name -> association key and direction -> whether its last quest in this direction was answered correctly
  final Map<String, Map<RecentErrorId, bool>> lastAnswerOkThisSession = {};
  /// the knowledge fields are reduced to the recent errors: learned state is neither used nor persisted
  final bool recentErrorsMode;
  bool isPlaying = false;
  bool isLearning = false;
  bool answerRevealed = false; // learning only: the correct answer of the current quest is shown
  bool isEndlessQuiz = false;
  QuestData questData = QuestData('', '', '', List.empty(), '', false);
  int activeSubgroupSize = -1;
  int startTimestamp = -1;
  int endTimestamp = -1;
  int questCounter = 0;
  int questOkCounter = 0;
  bool countNewStateCallAsNewQuest = true;
  late Timer countdownTimer;
  Duration timerDuration = const Duration(seconds: -1);
  List<String> keysInLastQuest = List.empty();

  AssTraExecutionView( {required this.knowledgeFields, required this.execConfig, this.recentErrorsMode = false, super.key}) {
    reInitCollections();
    isPlaying = execConfig.startMode == StartMode.playing;
    isLearning = execConfig.startMode == StartMode.learning;
    keyValuePassiveSubgroup.addAll(findNotYetLearnedAssociations());
    startTimestamp = (DateTime.now()).millisecondsSinceEpoch;
    if (! isPlaying) {
      activeSubgroupSize = getActiveSubgroupSize(execConfig as TrainingConfig);
    } else {
      isEndlessQuiz = (execConfig as PlayingConfig).playingMode == PlayingMode.endlessQuiz;
    }
    fillUpActiveSubgroupIfNeeded();
  }

  @override
  State<AssTraExecutionView> createState() => _ExecutionState();

  int getActiveSubgroupSize(TrainingConfig trainingConfig) {
    if (trainingConfig.trainingMode == TrainingMode.muchKnowledge) {
      return appRuntimeData.appConfigData.getNumberOfSubgroupsForMuchKnowledge();
    } else if (trainingConfig.trainingMode == TrainingMode.someKnowledge) {
      return appRuntimeData.appConfigData.getNumberOfSubgroupsForSomeKnowledge();
    } else {
      return appRuntimeData.appConfigData.getNumberOfSubgroupsForLittleKnowledge();
    }
  }

  bool fillUpActiveSubgroupIfNeeded() {
    if (isPlaying) {
      if (keyValueActiveSubgroup.isEmpty) {
        keyValueActiveSubgroup.addAll(knowledgeFields.elementAt(0).keyValuePairs);
      }
    } else {
      if (keyValuePassiveSubgroup.isEmpty) return false;
      while (keyValueActiveSubgroup.length < activeSubgroupSize && keyValuePassiveSubgroup.isNotEmpty) {
        transferOneRandomEntryFromPassiveIntoActiveSubgroup();
      }
    }
    return true;
  }

  void transferOneRandomEntryFromPassiveIntoActiveSubgroup() {
    var randomIndex = random.nextInt(keyValuePassiveSubgroup.length);
    var key = keyValuePassiveSubgroup.keys.elementAt(randomIndex);
    var value = keyValuePassiveSubgroup.remove(key).toString();
    keyValueActiveSubgroup.addEntries({key:value}.entries);
  }

  void reInitCollections() {
    keyValueActiveSubgroup.clear();
    keyValuePassiveSubgroup.clear();
    wrongAnswered.clear();
    keysNumberCorrectlyAnsweredInSequence.clear();
    learnedAssociationKeysThisSession.clear();
    learnedForwardsThisSession.clear();
    learnedBackwardsThisSession.clear();
    keysNumberCorrectlyAnsweredDirection.clear();
    wrongAssociationsThisSession.clear();
    lastAnswerOkThisSession.clear();
  }

  /// number of associations learned in this execution in the given direction
  int getLearnedThisSession(bool reversed) {
    return (reversed ? learnedBackwardsThisSession : learnedForwardsThisSession).length;
  }

  /// the directions to learn: both for mixed (a one way field has forwards only)
  List<bool> getDirectionsToLearn() {
    if (knowledgeFields.elementAt(0).type == KnowledgeFieldType.oneWay.name) return const [false];
    return switch (execConfig.directionMode) {
      DirectionMode.forwards => const [false],
      DirectionMode.backwards => const [true],
      DirectionMode.mixed => const [false, true],
    };
  }

  /// learned in this execution or saved before; recent errors ignore the saved state,
  /// there a direction without a recent error for the key has nothing to learn
  bool isLearnedInDirection(String knowledgeFieldName, String key, bool reversed) {
    if ((reversed ? learnedBackwardsThisSession : learnedForwardsThisSession).contains(key)) return true;
    if (recentErrorsMode) return ! appRuntimeData.hasRecentError(knowledgeFieldName, key, reversed);
    var saved = reversed ? appRuntimeData.associationsLearned.backwardsLearned[knowledgeFieldName]
                         : appRuntimeData.associationsLearned.forwardsLearned[knowledgeFieldName];
    return saved?.contains(key) ?? false;
  }

  bool isLearnedInAllDirections(String knowledgeFieldName, String key) =>
      getDirectionsToLearn().every((reversed) => isLearnedInDirection(knowledgeFieldName, key, reversed));

  /// the direction to ask next: the one still to learn, a random one of both if mixed and nothing is learned yet
  bool chooseDirectionToLearn(String knowledgeFieldName, String key) {
    var open = getDirectionsToLearn().where((reversed) => ! isLearnedInDirection(knowledgeFieldName, key, reversed)).toList();
    if (open.isEmpty) return getDirectionsToLearn().first;
    return open[random.nextInt(open.length)];
  }

  /// recent errors mode only: the recent errors whose last quest in their direction was answered correctly
  List<WrongAssociation> getRemovableRecentErrors() {
    if (! recentErrorsMode) return const [];
    List<WrongAssociation> toReturn = [];
    lastAnswerOkThisSession.forEach((fieldName, lastAnswers) {
      var keyValuePairs = appRuntimeData.getKnowledgeField(fieldName).keyValuePairs;
      for (var error in lastAnswers.keys.where((error) => lastAnswers[error]!
          && appRuntimeData.hasRecentError(fieldName, error.key, error.reversed))) {
        toReturn.add(WrongAssociation(fieldName, error.key, keyValuePairs[error.key]!, reversed: error.reversed));
      }
    });
    return toReturn;
  }

  Map<String, String> findNotYetLearnedAssociations() {
    Map<String, String> toReturn = {};
    KnowledgeField knowledgeFieldToTrain = knowledgeFields.elementAt(0); // note areas cannot be trained !
    knowledgeFieldToTrain.keyValuePairs.forEach((key, value) => toReturn.addEntries({key:value}.entries));
    // mixed: an association stays until it is learned in both directions, recent errors are trained even if learned before:
    // they stay until their directions with a recent error are learned
    toReturn.removeWhere((key, value) => isLearnedInAllDirections(knowledgeFieldToTrain.getName(), key));
    return toReturn;
  }

}

class _ExecutionState extends State<AssTraExecutionView> {
  _ExecutionState();

  final Set<String> truncatedAnswers = {}; // filled while building the answer buttons
  bool questionTruncated = false; // set while building the headline

  @override
  Widget build(BuildContext context) {
    if (widget.keyValuePassiveSubgroup.isEmpty && widget.keyValueActiveSubgroup.isEmpty) {
      return isNothingLeftToLearn() ? buildAllLearnedView() : createDoneWithTrainingView();
    }
    if (widget.questCounter == 0) widget.questData = getNextQuestData();
    if (widget.countNewStateCallAsNewQuest) {
      widget.questCounter++;
    }
    widget.countNewStateCallAsNewQuest = false;

    if (widget.timerDuration.inSeconds == -1 && widget.isPlaying
        && (widget.execConfig as PlayingConfig).playingMode == PlayingMode.race) {
      startTimer();
    }
    return Scaffold(
        appBar: widget.isEndlessQuiz ? null : AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: true),
        body: getInternalScaffold()
    );
  }

  Scaffold getInternalScaffold() {
    // never lower than needed to show all kMaxAnswerLines lines completely
    double height = answerButtonHeight();
    double fontSize = kAnswerFontSize;
    double yDiff = MediaQuery.of(context).size.height / kAnswerButtonGapDivisor;

    // the footer row is pinned to the bottom of the screen; only the question and answers scroll if they get too tall
    return Scaffold(
        body: SafeArea(child: Column(children: <Widget>[
          Expanded(child: widget.isLearning ? buildLearningArea() : CustomScrollView(slivers: <Widget>[
            SliverToBoxAdapter(child: Padding(
                padding: const EdgeInsets.fromLTRB(30, 30, 30, 10), // small bottom padding: closer to the first answer
                child: GestureDetector(
                    onTap: () { if (questionTruncated) AssTraDialogUtil.showFullTextBox(context, widget.questData.question); },
                    child: LayoutBuilder(builder: (context, constraints) =>
                        buildQuestionText(context, widget.questData.question, constraints.maxWidth))))),
            // Free space below the question is distributed evenly around the answers (on top of the regular gap);
            // if the answers need more than the available space, they keep the regular gap and the area scrolls.
            SliverPadding(
                padding: const EdgeInsets.fromLTRB(30, 0, 30, 30),
                sliver: SliverFillRemaining(hasScrollBody: false, child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: List.generate(widget.questData.possibleAnswers.length, (index) => Padding(
                        padding: EdgeInsets.fromLTRB(10, 5, 10, yDiff),
                        child: InkWell(
                            onTap: () {
                              takeAnswer(widget.questData.possibleAnswers[index]);
                            },
                            onLongPress: () => onAnswerLongPress(widget.questData.possibleAnswers[index]),
                            splashColor: Colors.purple,
                            radius: 15,
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                  color: getColorForAnswer(index),
                                  border: getBorderForAnswer(index)
                              ),
                              height: height,
                              child: Center(
                                  child: LayoutBuilder(builder: (context, constraints) =>
                                      buildAnswerText(context, widget.questData.possibleAnswers[index],
                                          getTextStyleForAnswer(index, fontSize), constraints.maxWidth)
                                  )
                              ),
                            ))
                    ))
                ))),
          ])),
          Padding(padding: const EdgeInsets.fromLTRB(30, 0, 30, 10), child: createBottomRow()),
        ]))
    );
  }

  Row createBottomRow() {
    String type = widget.execConfig.startMode.displayValue;
    if (widget.isEndlessQuiz) {
      type = PlayingMode.endlessQuiz.displayValue;
    }
    return Row(children: [
      IconButton(onPressed: () => AssTraDialogUtil.showInfoBox(context, type, createInfoText()),
                 icon: const Icon(infoIcon, color: infoIconColor)),
      const Spacer(),
      // may shrink on narrow screens or with a large system font instead of overflowing the row
      Flexible(child: FittedBox(fit: BoxFit.scaleDown,
          child: AssTraStringUtil.markdownStringToSizedText22("${createProgressInfoString()}  "))),
      const Spacer(),
      Visibility(visible: widget.isPlaying,
                 child: const SizedBox(height: 20, child: iksLogoOhneSchrift)),
      Visibility(visible: ! widget.isPlaying,
                 child: ElevatedButton(onPressed: () => onPressStop(),
                        style: cancelButtonStyle,
                        child: const Text(textExecutionStop)
                 ),
      )
    ]);
  }

  String createInfoText() {
    if (widget.isPlaying) {
      var playingConfig = widget.execConfig as PlayingConfig;
      String knowledgeString = "Knowledge Field *${widget.knowledgeFields.elementAt(0).getName()}*";
      if (widget.knowledgeFields.length > 1) {
        knowledgeString = "Knowledge Area *${widget.knowledgeFields.elementAt(0).knowledgeArea}*";
      }
      if (playingConfig.playingMode == PlayingMode.race) {
        return textInfoRace.replaceFirst("<X>", knowledgeString)
                           .replaceFirst("<Y>", AssTraStringUtil.secondsToShortString(playingConfig.duration));
      } else if (playingConfig.playingMode == PlayingMode.match) {
        return textInfoMatch.replaceFirst("<X>", knowledgeString)
                            .replaceFirst("<Y>", (widget.questCounter-1).toString())
                            .replaceFirst("<Z>", playingConfig.duration.toString());
      } else {
        var numAssociations = widget.knowledgeFields.map((e) => e.keyValuePairs.length).reduce((a, b) => a + b);
        return textInfoEndlessQuiz.replaceFirst("<X>", numAssociations.toString())
                                  .replaceFirst("<Y>", widget.knowledgeFields.length.toString())
                                  .replaceFirst("<Z>", appRuntimeData.endlessQuizData.getLastTotalScore().toString());
      }
    } else {
      var progress = getLearnProgress();
      return textInfoTraining.replaceFirst("<X>", widget.knowledgeFields.elementAt(0).getName())
                             .replaceFirst("<Y>", progress.total.toString())
                             .replaceFirst("<Z>", progress.forward.toString())
                             .replaceFirst("<V>", progress.backward.toString());
    }
  }

  /// training and learning: the saved learned state of the knowledge field,
  /// for recent errors (never saved) the progress of this execution
  ({int total, int forward, int backward}) getLearnProgress() {
    if (widget.recentErrorsMode) {
      return (total: widget.knowledgeFields.elementAt(0).keyValuePairs.length,
              forward: widget.getLearnedThisSession(false),
              backward: widget.getLearnedThisSession(true));
    }
    var knowledgeFieldName = widget.questData.knowledgeFieldName;
    return (total: appRuntimeData.getKnowledgeField(knowledgeFieldName).keyValuePairs.length,
            forward: appRuntimeData.associationsLearned.forwardsLearned[knowledgeFieldName]?.length ?? 0,
            backward: appRuntimeData.associationsLearned.backwardsLearned[knowledgeFieldName]?.length ?? 0);
  }

  String createProgressInfoString() {
    if (widget.isPlaying) {
      var playingConfig = widget.execConfig as PlayingConfig;
      if (playingConfig.playingMode == PlayingMode.race) {
        return AssTraStringUtil.durationToString(widget.timerDuration);
      } else if (playingConfig.playingMode == PlayingMode.match) {
        return '${widget.questCounter} / ${playingConfig.duration}';
      } else {
        return appRuntimeData.endlessQuizData.getLastTotalScore().toString();
      }
    } else {
      var progress = getLearnProgress();
      return "${progress.total} | ${progress.forward} | ${progress.backward}";
    }
  }

  void navigateToResultPage() {
    int currentTimestamp = (DateTime.now()).millisecondsSinceEpoch;
    int duration = currentTimestamp-widget.startTimestamp;
    ExecResult result = ExecResult(widget.execConfig, widget.knowledgeFields,
                                   duration, widget.questCounter, widget.questOkCounter,
                                   getTotalAssNumber(), getLearnedAssNumber(),
                                   wrongAssociations: widget.wrongAssociationsThisSession,
                                   recentErrorsMode: widget.recentErrorsMode,
                                   removableRecentErrors: widget.getRemovableRecentErrors());
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => AssTraExecResultView(execResult: result)),
    );
  }

  int getTotalAssNumber() {
    var keys = List.empty(growable: true);
    keys.addAll(widget.wrongAnswered.keys);
    widget.keysNumberCorrectlyAnsweredInSequence.keys.where((element) => !keys.contains(element)).forEach((element) {keys.add(element);});
    return keys.length + getLearnedAssNumber();
  }

  int getLearnedAssNumber() {
    return widget.learnedAssociationKeysThisSession.length;
  }

  Border getBorderForAnswer(int index) {
    if (widget.questData.actualAnswer == null) {
      return Border.all(color: Colors.purple, width: 2);
    }

    String? answerForIndex = widget.questData.possibleAnswers.elementAt(index);
    if (answerForIndex == widget.questData.correctAnswer) {
      if (answerForIndex == widget.questData.actualAnswer) {
        return Border.all(color: Colors.green.shade600, width: 5);
      } else {
        return Border.all(color: Colors.green.shade600, width: 8);
      }
    }

    if (answerForIndex == widget.questData.actualAnswer) {
      return Border.all(color: Colors.red.shade800, width: 8);
    }

    return Border.all(color: Colors.purple, width: 2);
  }

  /// the correct answer is green, a wrong chosen one red: the whole button is filled, a text background would leave thin gaps between the lines
  Color getColorForAnswer(int index) {
    const neutral = Color.fromRGBO(220, 220, 220, 100);
    if (widget.questData.actualAnswer == null) return neutral;

    String? answerForIndex = widget.questData.possibleAnswers.elementAt(index);
    if (answerForIndex == widget.questData.correctAnswer) return Colors.green;
    if (answerForIndex == widget.questData.actualAnswer) return Colors.red;
    return neutral;
  }

  TextStyle getTextStyleForAnswer(int index, double? fontSize) {
    if (getColorForAnswer(index) == Colors.green || getColorForAnswer(index) == Colors.red) {
      return TextStyle(color: Colors.white, fontSize: fontSize);
    }
    return TextStyle(fontSize: fontSize);
  }

  /// never lower than needed to show all [kMaxAnswerLines] lines completely
  double answerButtonHeight() {
    double minHeight = kMaxAnswerLines * kAnswerFontSize * kAnswerLineHeight + kAnswerButtonVerticalReserve;
    return max(MediaQuery.of(context).size.height / kAnswerButtonHeightDivisor, minHeight);
  }

  void takeAnswer(String actualAnswer) {
    if (widget.questData.actualAnswer != null) return; // quest already answered, ignore further clicks
    storeAnswer(actualAnswer);
    setState(() {});
    scheduleNextQuest();
  }

  /// Training and game show the result for a moment first, learning goes on at once (the answer was already visible).
  void scheduleNextQuest() {
    if (widget.isLearning) {
      startNewQuestOrExit();
    } else {
      Future.delayed(Duration(milliseconds: appRuntimeData.appConfigData.getMillisToWaitForNewQuest()),() => startNewQuestOrExit());
    }
  }

  /// Learning has no answer buttons: first Skip / Tell, after revealing the answer Correct / Wrong.
  /// The buttons always sit in the vertical middle of the area, the revealed answer is centered between question and buttons.
  Widget buildLearningArea() {
    const buttonHalfHeight = kLearningButtonHeight / 2;
    return LayoutBuilder(builder: (context, constraints) {
      final topHeight = max(0.0, constraints.maxHeight / 2 - buttonHalfHeight);
      return Stack(fit: StackFit.expand, children: [
        Positioned(left: 0, right: 0, top: 0, height: topHeight, child: Padding(
            padding: const EdgeInsets.fromLTRB(30, 30, 30, 0),
            child: Column(children: [
              GestureDetector(
                  onTap: () { if (questionTruncated) AssTraDialogUtil.showFullTextBox(context, widget.questData.question); },
                  child: LayoutBuilder(builder: (context, constraints) =>
                      buildQuestionText(context, widget.questData.question, constraints.maxWidth))),
              if (widget.answerRevealed) Expanded(child: LayoutBuilder(builder: (context, constraints) =>
                  SingleChildScrollView(child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight),
                      child: Center(child: buildLearningAnswer()))))),
            ]))),
        Center(child: buildLearningButtons()),
      ]);
    });
  }

  Widget buildLearningButtons() {
    const boldText = TextStyle(fontWeight: FontWeight.bold, fontSize: 20);
    final bigSize = ElevatedButton.styleFrom(minimumSize: const Size(kLearningButtonWidth, kLearningButtonHeight));
    final List<Widget> buttons;
    if (!widget.answerRevealed) {
      final tellStyle = ElevatedButton.styleFrom(foregroundColor: Colors.white, backgroundColor: Colors.orange.shade800, textStyle: boldText);
      buttons = [
        ElevatedButton(onPressed: onLearningSkip, style: okButtonStyle.merge(bigSize), child: const Text(textExecutionSkipButton)),
        ElevatedButton(onPressed: onTell, style: tellStyle.merge(bigSize), child: const Text(textExecutionTellButton)),
      ];
    } else {
      final correctStyle = ElevatedButton.styleFrom(foregroundColor: Colors.white, backgroundColor: Colors.green.shade600, textStyle: boldText);
      final wrongStyle = ElevatedButton.styleFrom(foregroundColor: Colors.white, backgroundColor: Colors.red.shade800, textStyle: boldText);
      buttons = [
        ElevatedButton(onPressed: () => onSelfAssessment(true), style: correctStyle.merge(bigSize), child: const Text(textExecutionCorrectButton)),
        ElevatedButton(onPressed: () => onSelfAssessment(false), style: wrongStyle.merge(bigSize), child: const Text(textExecutionWrongButton)),
      ];
    }
    // Wrap instead of Row: on narrow screens or with a large system font the buttons go to a second line
    return Padding(padding: const EdgeInsets.symmetric(horizontal: 30), child: SizedBox(width: double.infinity,
        child: Wrap(alignment: WrapAlignment.spaceEvenly, spacing: 20, runSpacing: 10, children: buttons)));
  }

  Widget buildLearningAnswer() {
    final answer = learningAnswerText(widget.questData.correctAnswers);
    return GestureDetector(
        onTap: () { if (truncatedAnswers.contains(answer)) AssTraDialogUtil.showFullTextBox(context, answer); },
        child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
                color: const Color.fromRGBO(220, 220, 220, 100),
                border: Border.all(color: Colors.green.shade600, width: 5)),
            height: answerButtonHeight(),
            width: double.infinity,
            child: Center(child: LayoutBuilder(builder: (context, constraints) =>
                buildAnswerText(context, answer, const TextStyle(fontSize: kAnswerFontSize), constraints.maxWidth)))));
  }

  /// backwards several keys may share the asked value: all of them are shown, numbered
  String learningAnswerText(List<String> correctAnswers) {
    if (correctAnswers.length == 1) return correctAnswers.single;
    return List.generate(correctAnswers.length, (i) => '${i + 1}. ${correctAnswers[i]}').join(', ');
  }

  void onTell() {
    setState(() => widget.answerRevealed = true);
  }

  void onLearningSkip() {
    if (widget.questData.actualAnswer != null) return;
    skipAssociation(widget.questData.correctAnswer);
  }

  /// The user rates himself: counts like a correct or a wrong answer in training.
  void onSelfAssessment(bool answerOk) {
    if (widget.questData.actualAnswer != null) return;
    storeAnswer(answerOk ? widget.questData.correctAnswer : '', answerOk: answerOk);
    scheduleNextQuest();
  }

  /// Shows the answer text, cut to [kMaxAnswerLines] lines and marked with [kTruncPrefix]/[kTruncSuffix] if it does not fit.
  Widget buildAnswerText(BuildContext textContext, String answer, TextStyle baseStyle, double maxWidth) {
    // measure exactly like the Text widget renders: theme default style, system font scale, text direction
    final defaultStyle = DefaultTextStyle.of(textContext).style;
    final textScaler = MediaQuery.textScalerOf(textContext);
    final textDirection = Directionality.of(textContext);
    bool fits(TextSpan span, int lines) {
      final painter = TextPainter(text: TextSpan(style: defaultStyle, children: [span]),
          textDirection: textDirection, textScaler: textScaler, maxLines: lines)
        ..layout(maxWidth: maxWidth);
      return !painter.didExceedMaxLines;
    }
    // up to two lines: same line spacing as the headline, three lines need the tighter spacing to fit the button
    if (fits(TextSpan(text: answer, style: baseStyle), 2)) {
      truncatedAnswers.remove(answer);
      return Text(answer, style: baseStyle, maxLines: 2);
    }
    final style = baseStyle.copyWith(height: kAnswerLineHeight);
    if (fits(TextSpan(text: answer, style: style), kMaxAnswerLines)) {
      truncatedAnswers.remove(answer);
      return Text(answer, style: style, maxLines: kMaxAnswerLines);
    }
    truncatedAnswers.add(answer);

    final markerStyle = style.copyWith(color: style.color ?? Colors.grey.shade600, fontWeight: FontWeight.bold);
    // measured with exactly the spans that are rendered (bold markers are wider), so the suffix always stays visible
    TextSpan spanFor(int length) => TextSpan(style: style, children: [
      TextSpan(text: kTruncPrefix, style: markerStyle),
      TextSpan(text: answer.substring(0, length).trimRight()),
      TextSpan(text: kTruncSuffix, style: markerStyle),
    ]);
    int low = 0, high = answer.length;
    while (low < high) {
      int mid = (low + high + 1) ~/ 2;
      if (fits(spanFor(mid), kMaxAnswerLines)) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return Text.rich(spanFor(low), maxLines: kMaxAnswerLines);
  }

  /// Shows the question (headline), cut to [kMaxQuestionLines] lines and marked with [kTruncPrefix]/[kTruncSuffix] if it does not fit.
  Widget buildQuestionText(BuildContext textContext, String question, double maxWidth) {
    final defaultStyle = DefaultTextStyle.of(textContext).style;
    final textScaler = MediaQuery.textScalerOf(textContext);
    final textDirection = Directionality.of(textContext);
    bool fits(List<InlineSpan> spans) {
      final painter = TextPainter(text: TextSpan(style: defaultStyle, children: spans),
          textDirection: textDirection, textScaler: textScaler, maxLines: kMaxQuestionLines)
        ..layout(maxWidth: maxWidth);
      return !painter.didExceedMaxLines;
    }
    final fullSpans = AssTraStringUtil.toMarkdownLineSpans(question, kQuestionFontSize);
    if (fits(fullSpans)) {
      questionTruncated = false;
      return Text.rich(TextSpan(children: fullSpans));
    }
    questionTruncated = true;

    final markerStyle = TextStyle(fontSize: kQuestionFontSize, fontWeight: FontWeight.bold, color: Colors.grey.shade600);
    List<InlineSpan> spansFor(int length) => [
      TextSpan(text: kTruncPrefix, style: markerStyle),
      ...AssTraStringUtil.toMarkdownLineSpans(question.substring(0, length).trimRight(), kQuestionFontSize),
      TextSpan(text: kTruncSuffix, style: markerStyle),
    ];
    int low = 0, high = question.length;
    while (low < high) {
      int mid = (low + high + 1) ~/ 2;
      if (fits(spansFor(mid))) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return Text.rich(TextSpan(children: spansFor(low)), maxLines: kMaxQuestionLines);
  }

  Future<void> offerSkipOfAssociation(String pressedAnswer) async {
    if (widget.isPlaying || widget.questData.actualAnswer != null) return;
    if (pressedAnswer != widget.questData.correctAnswer) return;
    bool skip = await AssTraDialogUtil.showDecisionBox(context, textExecutionSkipTitle, textExecutionSkipQuestion);
    if (!mounted || widget.questData.actualAnswer != null) return;
    if (skip) {
      skipAssociation(pressedAnswer);
    } else {
      takeAnswer(pressedAnswer);
    }
  }

  /// Long press: full-text dialog for truncated answers, otherwise the plain skip question.
  void onAnswerLongPress(String answer) {
    if (truncatedAnswers.contains(answer)) {
      showFullAnswer(answer);
    } else {
      offerSkipOfAssociation(answer);
    }
  }

  Future<void> showFullAnswer(String pressedAnswer) async {
    if (widget.questData.actualAnswer != null) return;
    bool canSkip = !widget.isPlaying && pressedAnswer == widget.questData.correctAnswer;
    AnswerChoice choice = await AssTraDialogUtil.showAnswerBox(context, pressedAnswer,
        canSkip ? textExecutionSkipHint : null);
    if (!mounted || widget.questData.actualAnswer != null) return;
    if (choice == AnswerChoice.select) {
      takeAnswer(pressedAnswer);
    } else if (choice == AnswerChoice.skip) {
      skipAssociation(pressedAnswer);
    }
  }

  void skipAssociation(String pressedAnswer) {
    widget.questData.actualAnswer = pressedAnswer;
    widget.questOkCounter++;
    recordLastAnswer(true);
    removeResolvedRecentErrors();
    for (var key in widget.questData.associationKeys) {
      markLearned(key, widget.questData.directionReversed);
    }
    setState(() {});
    scheduleNextQuest();
  }

  /// [answerOk] overrides the comparison with the correct answer (learning: the user rates himself).
  void storeAnswer(String actualAnswer, {bool? answerOk}) {
    widget.questData.actualAnswer = actualAnswer;
    answerOk ??= widget.questData.correctAnswer == actualAnswer;
    if (answerOk) widget.questOkCounter++;
    recordLastAnswer(answerOk);
    if (!answerOk) recordWrongAssociations();
    if (answerOk) removeResolvedRecentErrors();
    if (widget.isEndlessQuiz) {
      saveEndlessQuizResult(answerOk);
    } else {
      storeTrainingResult(answerOk, actualAnswer);
    }
  }

  /// collects the associations of the current quest for this session (once per direction) and as recent errors (persistent),
  /// training or playing the recent errors themselves leaves them unchanged
  void recordWrongAssociations() {
    String fieldName = widget.questData.knowledgeFieldName;
    bool reversed = widget.questData.directionReversed;
    for (var key in widget.questData.associationKeys) {
      if (widget.wrongAssociationsThisSession.any((e) => e.knowledgeFieldName == fieldName && e.id == (key: key, reversed: reversed))) continue;
      String value = appRuntimeData.getKnowledgeField(fieldName).keyValuePairs[key]!;
      widget.wrongAssociationsThisSession.add(WrongAssociation(fieldName, key, value, reversed: reversed));
      if (! widget.recentErrorsMode) appRuntimeData.addRecentError(fieldName, key, reversed);
    }
  }

  /// a correct answer or a skip resolves the recent errors of its associations in the asked direction only
  /// (recent errors mode keeps them until the results view)
  void removeResolvedRecentErrors() {
    if (widget.recentErrorsMode) return;
    bool reversed = widget.questData.directionReversed;
    appRuntimeData.removeRecentErrorIds(widget.questData.knowledgeFieldName,
        widget.questData.associationKeys.map((key) => (key: key, reversed: reversed)).toList());
  }

  /// a later quest of the same association in the same direction overrides the earlier result
  void recordLastAnswer(bool answerOk) {
    var lastAnswers = widget.lastAnswerOkThisSession.putIfAbsent(widget.questData.knowledgeFieldName, () => {});
    for (var key in widget.questData.associationKeys) {
      lastAnswers[(key: key, reversed: widget.questData.directionReversed)] = answerOk;
    }
  }

  void saveEndlessQuizResult(bool answerOk) {
    EndlessQuizProperties quizData = appRuntimeData.endlessQuizData;
    quizData = AssTraEndlessQuizView.updatedEndlessQuizData(quizData, answerOk);
    appRuntimeData.saveEndlessQuizData(quizData);
  }

  void storeTrainingResult(bool answerOk, String actualAnswer) {
    for (var key in widget.questData.associationKeys) {
      if ( ! widget.keysNumberCorrectlyAnsweredDirection.containsKey(key)) {
        bool value = widget.questData.directionReversed;
        widget.keysNumberCorrectlyAnsweredDirection.addEntries({key:value}.entries);
      }

      if (answerOk) {
        increaseNumberInMap(widget.keysNumberCorrectlyAnsweredInSequence, key);
        checkLearnSuccess(key);
      } else {
        increaseNumberInMap(widget.wrongAnswered, key);
        resetNumberCorrectAnsweredInSequence(key);
      }
    }
  }


  void startNewQuestOrExit() {
    bool doneWithExecution = false;
    if (widget.isPlaying) {
      widget.questData.associationKeys.forEach(widget.keyValueActiveSubgroup.remove);
      doneWithExecution = checkPlayingDone();
    } else {
      doneWithExecution = widget.keyValueActiveSubgroup.isEmpty && widget.keyValuePassiveSubgroup.isEmpty;
    }

    if (doneWithExecution) {
      navigateToResultPage();
    } else {
      bool ok = widget.fillUpActiveSubgroupIfNeeded();
      if (! ok) doneWithExecution = true;
          widget.questData = getNextQuestData();
      widget.answerRevealed = false;
      widget.countNewStateCallAsNewQuest = true;
      setState((){});
    }
  }

  QuestData getNextQuestData() {
    var index = widget.random.nextInt(widget.knowledgeFields.length);
    KnowledgeField knowledgeField = widget.knowledgeFields.elementAt(index);
    Map<String,String> allKeyValuePairs = {};
    // the answers come from the complete knowledge field, also if the quests are reduced to the recent errors
    var answerSource = widget.recentErrorsMode ? appRuntimeData.getKnowledgeField(knowledgeField.getName()) : knowledgeField;
    allKeyValuePairs.addEntries(answerSource.keyValuePairs.entries);
    var activeKeyValuePairs = widget.keyValueActiveSubgroup;
    // several knowledge fields: the active subgroup holds the first field only, the quest must come from the chosen one
    if (widget.isEndlessQuiz || (widget.isPlaying && widget.knowledgeFields.length > 1)) activeKeyValuePairs = knowledgeField.keyValuePairs;

    String associationKey = drawAssociationKey(activeKeyValuePairs);
    String associationValue = knowledgeField.keyValuePairs[associationKey]!;
    bool reversedDirection = isDirectionReversed(knowledgeField, associationKey);
    List<String> associationKeys = [associationKey];
    String questKey = associationKey;
    String correctAnswer = associationValue;
    List<String> correctAnswers = [associationValue];
    List<String> wrongAnswerCandidates;
    if (reversedDirection) {
      // several keys may share the asked value: the drawn key is the correct answer, the others are never offered as wrong answers
      questKey = associationValue;
      correctAnswer = associationKey;
      correctAnswers = allKeyValuePairs.keys.where((key) => allKeyValuePairs[key] == associationValue).toList();
      wrongAnswerCandidates = allKeyValuePairs.keys.where((key) => allKeyValuePairs[key] != associationValue).toList();
      if (widget.isLearning) associationKeys = findBackwardsLearningGroup(knowledgeField, associationKey);
    } else {
      wrongAnswerCandidates = allKeyValuePairs.values.where((value) => value != associationValue).toSet().toList();
    }
    widget.keysInLastQuest = associationKeys;

    // fields with few distinct values get fewer answers
    wrongAnswerCandidates.shuffle(widget.random);
    // the first wrong answer is the one most similar to the correct answer, the others stay random
    var mostSimilar = AssTraStringUtil.findMostSimilar(correctAnswer, wrongAnswerCandidates);
    if (mostSimilar != null) {
      wrongAnswerCandidates.remove(mostSimilar);
      wrongAnswerCandidates.insert(0, mostSimilar);
    }
    var numberOfWrongAnswers = min(appRuntimeData.appConfigData.getNumberOfAnswersInQuest() - 1, wrongAnswerCandidates.length);
    List<String> questAnswers = [correctAnswer, ...wrongAnswerCandidates.take(numberOfWrongAnswers)];

    String question = knowledgeField.getForwardQuestion(questKey);
    if (reversedDirection) question = knowledgeField.getBackwardQuestion(questKey);

    questAnswers.shuffle(widget.random);
    return QuestData(knowledgeField.getName(), question, questKey,
                     questAnswers, correctAnswer, reversedDirection,
                     associationKeys: associationKeys, correctAnswers: correctAnswers);
  }

  /// not the same association (learning backwards: the same group) twice in a row, if there is an alternative
  String drawAssociationKey(Map<String,String> activeKeyValuePairs) {
    var candidates = activeKeyValuePairs.keys.where((key) => !widget.keysInLastQuest.contains(key)).toList();
    if (candidates.isEmpty) candidates = activeKeyValuePairs.keys.toList();
    return candidates.elementAt(widget.random.nextInt(candidates.length));
  }

  /// Learning backwards asks a value once for all keys sharing it, as far as they are still to be learned backwards.
  /// Their direction is fixed together, so in mixed mode none of them is asked forwards meanwhile.
  List<String> findBackwardsLearningGroup(KnowledgeField knowledgeField, String associationKey) {
    String value = knowledgeField.keyValuePairs[associationKey]!;
    List<String> group = knowledgeField.keyValuePairs.keys.where((key) => key == associationKey
        || (knowledgeField.keyValuePairs[key] == value
            && (widget.keyValueActiveSubgroup.containsKey(key) || widget.keyValuePassiveSubgroup.containsKey(key))
            && ! widget.isLearnedInDirection(knowledgeField.getName(), key, true)
            && widget.keysNumberCorrectlyAnsweredDirection[key] != false)).toList();
    for (var key in group) {
      widget.keysNumberCorrectlyAnsweredDirection.putIfAbsent(key, () => true);
    }
    return group;
  }

  bool isDirectionReversed(KnowledgeField knowledgeField, String key) {
    if (knowledgeField.type == KnowledgeFieldType.oneWay.name) return false;
    if (widget.keysNumberCorrectlyAnsweredDirection.containsKey(key)) return widget.keysNumberCorrectlyAnsweredDirection[key] as bool;
    return widget.chooseDirectionToLearn(knowledgeField.getName(), key);
  }

  bool checkPlayingDone() {
    PlayingConfig playingConfig = widget.execConfig as PlayingConfig;
    if (widget.isEndlessQuiz) {
      return false;
    } else if (playingConfig.playingMode == PlayingMode.race) {
      return widget.timerDuration.inSeconds == 0;
    } else {
      return widget.questCounter >= playingConfig.duration;
    }
  }

  @override
  void initState() {
    super.initState();
  }

  void startTimer() {
    widget.timerDuration = Duration(seconds: (widget.execConfig as PlayingConfig).duration);
    widget.countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {setCountDown();});
  }

  setCountDown() {
    int secsToGo = widget.timerDuration.inSeconds;
    if (secsToGo == 0) {
      setState(() {
        widget.countdownTimer.cancel();
      });
    } else {
      setState(() {
        secsToGo--;
        widget.timerDuration = Duration(seconds: secsToGo);
      });
    }
  }

  onPressStop() {
    navigateToResultPage();
  }

  void increaseNumberInMap(Map<String, int> map, String key) {
    if (map.containsKey(key)) {
      int number = map[key] as int;
      number++;
      map.addEntries(({key:number}.entries));
    } else {
      map.addEntries(({key:1}.entries));
    }
  }

  void resetNumberCorrectAnsweredInSequence(String questKey) {
    if (widget.keysNumberCorrectlyAnsweredInSequence.containsKey(questKey)) {
      widget.keysNumberCorrectlyAnsweredInSequence.addEntries(({questKey:0}.entries));
    }
  }


  void checkLearnSuccess(String learnedAssociationKey) {
    int numberOfCorrectAnswersInSequence = widget.keysNumberCorrectlyAnsweredInSequence[learnedAssociationKey] as int;
/*
    print("-----------------");
    print(widget.questData.directionReversed);
    print(widget.questData);
    print(widget.keysNumberCorrectlyAnsweredInSequence);
    print(widget.keyValueActiveSubgroup);
    print("is " + numberOfCorrectAnswersInSequence.toString() + " == " + appRuntimeData.appConfigData.getNumberOfCorrectAnswersToJudgeLearned().toString());
    print("-----------------");
*/
    if (appRuntimeData.appConfigData.getNumberOfCorrectAnswersToJudgeLearned() == numberOfCorrectAnswersInSequence) {
      markLearned(learnedAssociationKey, widget.questData.directionReversed);
    }
  }

  /// Learned in the given direction, saved at once (recent errors are learned for this session only).
  /// The association leaves the quests when all directions are learned, otherwise (mixed) it goes on in the other one.
  void markLearned(String key, bool reversed) {
    widget.learnedAssociationKeysThisSession.add(key);
    (reversed ? widget.learnedBackwardsThisSession : widget.learnedForwardsThisSession).add(key);
    if (! widget.recentErrorsMode) {
      appRuntimeData.saveAssociationsLearned(widget.questData.knowledgeFieldName, reversed, key);
    }
    widget.keysNumberCorrectlyAnsweredInSequence.remove(key);
    var knowledgeFieldName = widget.questData.knowledgeFieldName;
    if (widget.isLearnedInAllDirections(knowledgeFieldName, key)) {
      widget.keysNumberCorrectlyAnsweredDirection.putIfAbsent(key, () => reversed);
      widget.keyValueActiveSubgroup.remove(key);
      widget.keyValuePassiveSubgroup.remove(key); // learning backwards: shares its value with the asked key
    } else {
      widget.keysNumberCorrectlyAnsweredDirection[key] = widget.chooseDirectionToLearn(knowledgeFieldName, key);
    }
  }

  /// training or learning which found nothing to ask because everything was learned before
  bool isNothingLeftToLearn() {
    return ! widget.isPlaying && ! widget.recentErrorsMode && widget.questCounter == 0;
  }

  /// forwards or backwards: only this direction is concerned, mixed: both
  ({bool forwards, bool backwards}) getLearnedDirections() {
    var mode = widget.execConfig.directionMode;
    return (forwards: mode != DirectionMode.backwards, backwards: mode != DirectionMode.forwards);
  }

  Widget buildAllLearnedView() {
    var directions = getLearnedDirections();
    String infoText = textExecutionAllLearnedMixed;
    if (! directions.backwards) infoText = textExecutionAllLearnedForwards;
    if (! directions.forwards) infoText = textExecutionAllLearnedBackwards;
    var firstField = widget.knowledgeFields.elementAt(0);
    var fieldInfoStyle = standardTextStyle.copyWith(color: Colors.black);
    // same headers and knowledge field line as the start page
    return Scaffold(
        appBar: AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: true),
        body: Scaffold(
            appBar: AssTraAppBar(mainTitle: '', subTitle: textStartdialogTitle, subTitleSubLine: firstField.knowledgeArea, withFlowControlIcon: false),
            body: SafeArea(child: Column(children: <Widget>[
              Padding(padding: const EdgeInsets.fromLTRB(15, 15, 15, 0), child: Align(alignment: Alignment.topLeft,
                  child: SingleChildScrollView(scrollDirection: Axis.horizontal,
                      child: Text.rich(TextSpan(style: fieldInfoStyle, children: [
                        const TextSpan(text: textStartdialogFieldInfo),
                        TextSpan(text: firstField.getName(), style: const TextStyle(fontWeight: FontWeight.bold)),
                        TextSpan(text: ' (${firstField.keyValuePairs.length})')
                      ]))))),
              Expanded(child: Center(child: SingleChildScrollView(child: Padding(
                  padding: const EdgeInsets.all(30),
                  child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                    Text(textExecutionAllLearnedTitle, style: standardTextStyle.copyWith(fontSize: 24)),
                    const SizedBox(height: 15),
                    Text(infoText, style: fieldInfoStyle, textAlign: TextAlign.center),
                    const SizedBox(height: 30),
                    ElevatedButton(onPressed: resetLearnedState, style: resetButtonStyle, child: const Text(textExecutionResetLearnedButton)),
                    const SizedBox(height: 15),
                    ElevatedButton(onPressed: () => Navigator.pop(context), style: cancelButtonStyle, child: const Text(textExecutionBackButton)),
                  ]))))),
            ]))));
  }

  /// deletes the learned state of the chosen direction(s) after a confirmation and starts the same execution again
  Future<void> resetLearnedState() async {
    var directions = getLearnedDirections();
    String text = textExecutionResetLearnedMixed;
    if (! directions.backwards) text = textExecutionResetLearnedForwards;
    if (! directions.forwards) text = textExecutionResetLearnedBackwards;
    bool confirmed = await AssTraDialogUtil.showDecisionBox(context, textExecutionResetLearnedTitle, text);
    if (! confirmed) return;
    // the learned state is changed at once, only saving it runs on in the background
    unawaited(appRuntimeData.deleteAssociationsLearnedInDirection(widget.knowledgeFields.elementAt(0).getName(),
        forwards: directions.forwards, backwards: directions.backwards));
    if (! mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) =>
        AssTraExecutionView(knowledgeFields: widget.knowledgeFields, execConfig: widget.execConfig)));
  }

  AssTraExecResultView createDoneWithTrainingView() {
    ExecResult result = ExecResult(widget.execConfig, widget.knowledgeFields,
        0, widget.questCounter, widget.questOkCounter,
        getTotalAssNumber(), getLearnedAssNumber(),
        wrongAssociations: widget.wrongAssociationsThisSession,
        recentErrorsMode: widget.recentErrorsMode,
        removableRecentErrors: widget.getRemovableRecentErrors());

    return AssTraExecResultView(execResult: result);
  }

}
