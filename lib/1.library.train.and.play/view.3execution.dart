import 'dart:async';
import 'dart:math';

import 'package:asstra/1.library.train.and.play/texts/text.execution.dart';
import 'package:asstra/1.library.train.and.play/texts/text.startdialog.dart';
import 'package:asstra/1.library.train.and.play/view.4results.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.errors.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import '../common/utils/asstra.util.dialog.dart';
import '../common/widgets/asstra_app_bar.dart';
import 'do.execution.dart';
import 'do.train_and_play.dart';

const double kAnswerButtonHeightDivisor = 10;
const double kAnswerFontSize = 22; // same as the question headline
/// the progress in the middle of the footer: the number the user looks at while answering
const double kFooterProgressFontSize = 22;
const double kAnswerLineHeight = 1.1;
const double kAnswerLineRounding = 0.5; // a line is measured up to half a dp taller than kAnswerLineHeight says: the lines are rounded to whole pixels
const double kAnswerButtonVerticalReserve = 26; // padding (5) on both sides + widest border (8) on both sides
const double kAnswerButtonGapDivisor = 40;
const double kLearningButtonWidth = 140; // two buttons still fit next to each other on a 360 dp wide screen
const double kLearningButtonHeight = 64;
const int kLearningSkipLockMillis = 400; // longer than a double tap takes, far shorter than reading a new question
const int kMaxAnswerLines = 3;
const int kMaxQuestionLines = 5;
const double kQuestionFontSize = 22; // as in AssTraStringUtil.markdownStringToSizedText22
const String kTruncPrefix = '<<';
const String kTruncSuffix = '...>>';

/// Shows an [ExecutionSession]: the quests, the answers and the progress. The rules are the session's.
class AssTraExecutionView extends StatefulWidget {
  final ExecutionSession session;

  const AssTraExecutionView({required this.session, super.key});

  @override
  State<AssTraExecutionView> createState() => _ExecutionState();
}

class _ExecutionState extends State<AssTraExecutionView> with WidgetsBindingObserver {
  _ExecutionState();

  final Set<String> truncatedAnswers = {}; // filled while building the answer buttons
  bool questionTruncated = false; // set while building the headline
  Timer? countdownTimer; // race only
  bool countdownPaused = false; // the app is in the background, the countdown continues when it is back
  bool resultsShown = false; // the result page is on top of this one
  bool nextQuestPending = false; // the next quest was due while the result page was shown
  Timer? learningSkipLock; // learning only: active while Skip ignores taps, see scheduleNextQuest

  ExecutionSession get session => widget.session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (session.isRace && ! session.timeIsUp) startCountdown();
  }

  void startCountdown() {
    countdownTimer = Timer.periodic(const Duration(seconds: 1), onCountdownTick);
  }

  /// Nothing runs while the app is not in the foreground: the countdown stops and the time away is not played time.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      session.resume();
      if (countdownPaused) startCountdown();
      countdownPaused = false;
    } else {
      session.pause();
      if (countdownTimer?.isActive ?? false) {
        countdownTimer!.cancel();
        countdownPaused = true;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    countdownTimer?.cancel();
    learningSkipLock?.cancel();
    super.dispose();
  }

  /// race: the time is up at once, a quest which is still open is not answered anymore
  void onCountdownTick(Timer timer) {
    if (! mounted) {
      timer.cancel();
      return;
    }
    bool timeIsUp = session.tickCountdown();
    setState(() {});
    if (timeIsUp) {
      timer.cancel();
      navigateToResultPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (session.hasNothingToAsk()) {
      return session.isNothingLeftToLearn() ? buildAllLearnedView() : createDoneWithTrainingView();
    }
    session.beginQuestIfNeeded();
    var page = Scaffold(
        appBar: session.isEndlessQuiz ? null : const AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: true),
        body: getInternalScaffold()
    );
    // training and learning: back (arrow or system) is a break, like the Break button; the games are left as before
    if (session.isPlaying) return page;
    return PopScope(canPop: false,
        onPopInvokedWithResult: (didPop, _) { if (! didPop) onPressBreak(); },
        child: page);
  }

  Scaffold getInternalScaffold() {
    // never lower than needed to show all kMaxAnswerLines lines completely
    double height = answerButtonHeight();
    double fontSize = kAnswerFontSize;
    double yDiff = MediaQuery.of(context).size.height / kAnswerButtonGapDivisor;

    // the footer row is pinned to the bottom of the screen; only the question and answers scroll if they get too tall
    return Scaffold(
        body: SafeArea(child: Column(children: <Widget>[
          Expanded(child: session.isLearning ? buildLearningArea() : CustomScrollView(slivers: <Widget>[
            SliverToBoxAdapter(child: Padding(
                padding: const EdgeInsets.fromLTRB(30, 30, 30, 10), // small bottom padding: closer to the first answer
                child: GestureDetector(
                    onTap: () { if (questionTruncated) AssTraDialogUtil.showFullTextBox(context, session.questData.question); },
                    child: LayoutBuilder(builder: (context, constraints) =>
                        buildQuestionText(context, session.questData.question, constraints.maxWidth))))),
            // Free space below the question is distributed evenly around the answers (on top of the regular gap);
            // if the answers need more than the available space, they keep the regular gap and the area scrolls.
            SliverPadding(
                padding: const EdgeInsets.fromLTRB(30, 0, 30, 30),
                sliver: SliverFillRemaining(hasScrollBody: false, child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: List.generate(session.questData.possibleAnswers.length, (index) => Padding(
                        padding: EdgeInsets.fromLTRB(10, 5, 10, yDiff),
                        child: InkWell(
                            onTap: () {
                              takeAnswer(session.questData.possibleAnswers[index]);
                            },
                            onLongPress: () => onAnswerLongPress(session.questData.possibleAnswers[index]),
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
                                      buildAnswerText(context, session.questData.possibleAnswers[index],
                                          getTextStyleForAnswer(index, fontSize), constraints.maxWidth, answerTextHeight())
                                  )
                              ),
                            ))
                    ))
                ))),
          ])),
          Padding(padding: const EdgeInsets.fromLTRB(30, 0, 30, 10), child: LayoutBuilder(builder: (context, constraints) => createBottomRow(constraints.maxWidth))),
        ]))
    );
  }

  /// [maxWidth]: the width of the footer row, the break button may take what the info icon leaves
  Row createBottomRow(double maxWidth) {
    String type = session.execConfig.startMode.displayValue;
    if (session.isEndlessQuiz) {
      type = PlayingMode.endlessQuiz.displayValue;
    }
    return Row(children: [
      IconButton(onPressed: () => AssTraDialogUtil.showInfoBox(context, type, createInfoText()),
                 icon: const Icon(infoIcon, color: infoIconColor)),
      // the progress takes all the room between the info icon and the button, centred in it: Expanded, not a Flexible
      // with Spacers, which would give it only a third of the room. May shrink on narrow screens or with a large system font.
      Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown,
          child: Text("${createProgressInfoString()}  ",
              style: const TextStyle(fontSize: kFooterProgressFontSize, fontWeight: FontWeight.bold))))),
      Visibility(visible: session.isPlaying,
                 child: const SizedBox(height: 20, child: iksLogoOhneSchrift)),
      Visibility(visible: ! session.isPlaying,
                 // scaled down instead of overflowing the row with a large system font
                 child: ConstrainedBox(constraints: BoxConstraints(maxWidth: max(0, maxWidth - kMinInteractiveDimension)),
                        child: FittedBox(fit: BoxFit.scaleDown, child: ElevatedButton(onPressed: onPressBreak,
                               style: cancelButtonStyle,
                               child: const Text(textExecutionBreak)
                        ))),
      )
    ]);
  }

  String createInfoText() {
    if (session.isPlaying) {
      var config = session.execConfig;
      String knowledgeString = "Knowledge Field *${session.knowledgeFields.elementAt(0).getName()}*";
      if (session.knowledgeFields.length > 1) {
        knowledgeString = "Knowledge Area *${session.knowledgeFields.elementAt(0).knowledgeArea}*";
      }
      if (config is RaceConfig) {
        return textInfoRace.replaceFirst("<X>", knowledgeString)
                           .replaceFirst("<Y>", AssTraStringUtil.secondsToShortString(config.seconds));
      } else if (config is MatchConfig) {
        return textInfoMatch.replaceFirst("<X>", knowledgeString)
                            .replaceFirst("<Y>", (session.questCounter-1).toString())
                            .replaceFirst("<Z>", config.quests.toString());
      } else {
        var numAssociations = session.knowledgeFields.map((e) => e.keyValuePairs.length).reduce((a, b) => a + b);
        return textInfoEndlessQuiz.replaceFirst("<X>", numAssociations.toString())
                                  .replaceFirst("<Y>", session.knowledgeFields.length.toString())
                                  .replaceFirst("<Z>", session.runtime.endlessQuizData.getLastTotalScore().toString());
      }
    } else {
      var progress = session.getLearnProgress();
      return textInfoTraining.replaceFirst("<X>", session.knowledgeFields.elementAt(0).getName())
                             .replaceFirst("<Y>", progress.total.toString())
                             .replaceFirst("<Z>", progress.forward.toString())
                             .replaceFirst("<V>", progress.backward.toString());
    }
  }

  String createProgressInfoString() {
    if (session.isPlaying) {
      var config = session.execConfig;
      if (config is RaceConfig) {
        return AssTraStringUtil.durationToString(session.timerDuration);
      } else if (config is MatchConfig) {
        return '${session.questCounter} / ${config.quests}';
      } else {
        return session.runtime.endlessQuizData.getLastTotalScore().toString();
      }
    } else {
      var progress = session.getLearnProgress();
      return "${progress.total} | ${progress.forward} | ${progress.backward}";
    }
  }

  void navigateToResultPage() {
    if (resultsShown) return;
    resultsShown = true;
    var route = MaterialPageRoute<void>(builder: (context) => AssTraExecResultView(execResult: session.createResult()));
    // the time of a race is up: there is no quest left to go back to
    if (session.timeIsUp && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pushReplacement(context, route);
    } else {
      Navigator.push(context, route).then((_) {
        resultsShown = false;
        // the next quest was due while the results were shown: go on with it now
        if (mounted && nextQuestPending) {
          nextQuestPending = false;
          startNewQuestOrExit();
        }
      });
    }
  }

  Border getBorderForAnswer(int index) {
    if (session.questData.actualAnswer == null) {
      return Border.all(color: Colors.purple, width: 2);
    }

    String? answerForIndex = session.questData.possibleAnswers.elementAt(index);
    if (answerForIndex == session.questData.correctAnswer) {
      if (answerForIndex == session.questData.actualAnswer) {
        return Border.all(color: Colors.green.shade600, width: 5);
      } else {
        return Border.all(color: Colors.green.shade600, width: 8);
      }
    }

    if (answerForIndex == session.questData.actualAnswer) {
      return Border.all(color: Colors.red.shade800, width: 8);
    }

    return Border.all(color: Colors.purple, width: 2);
  }

  /// the correct answer is green, a wrong chosen one red: the whole button is filled, a text background would leave thin gaps between the lines
  Color getColorForAnswer(int index) {
    const neutral = Color.fromRGBO(220, 220, 220, 1);
    if (session.questData.actualAnswer == null) return neutral;

    String? answerForIndex = session.questData.possibleAnswers.elementAt(index);
    if (answerForIndex == session.questData.correctAnswer) return Colors.green;
    if (answerForIndex == session.questData.actualAnswer) return Colors.red;
    return neutral;
  }

  TextStyle getTextStyleForAnswer(int index, double? fontSize) {
    if (getColorForAnswer(index) == Colors.green || getColorForAnswer(index) == Colors.red) {
      return TextStyle(color: Colors.white, fontSize: fontSize);
    }
    return TextStyle(fontSize: fontSize);
  }

  /// never lower than needed to show all [kMaxAnswerLines] lines completely, at the system font size the text is shown with
  double answerButtonHeight() {
    double scaledFontSize = MediaQuery.textScalerOf(context).scale(kAnswerFontSize);
    double minHeight = kMaxAnswerLines * (scaledFontSize * kAnswerLineHeight + kAnswerLineRounding) + kAnswerButtonVerticalReserve;
    return max(MediaQuery.of(context).size.height / kAnswerButtonHeightDivisor, minHeight);
  }

  /// the height for the text inside a button: the same for every border width (the border changes when an answer is rated),
  /// so the text does not move or reach into the border
  double answerTextHeight() => answerButtonHeight() - kAnswerButtonVerticalReserve;

  void takeAnswer(String actualAnswer) {
    if (session.questData.actualAnswer != null || session.timeIsUp) return; // quest already answered or game over, ignore further clicks
    session.storeAnswer(actualAnswer);
    setState(() {});
    scheduleNextQuest();
  }

  /// Training and game show the result for a moment first, learning goes on at once (the answer was already visible).
  /// In learning the new Skip button sits where the pressed Correct, Wrong or Skip button was: the second tap of a double tap
  /// would skip the new quest unseen, so Skip ignores taps for a moment.
  void scheduleNextQuest() {
    if (session.isLearning) {
      learningSkipLock?.cancel();
      learningSkipLock = Timer(const Duration(milliseconds: kLearningSkipLockMillis), () {});
      startNewQuestOrExit();
    } else {
      Future.delayed(Duration(milliseconds: session.runtime.appConfigData.getMillisToWaitForNewQuest()), startNewQuestOrExit);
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
                  onTap: () { if (questionTruncated) AssTraDialogUtil.showFullTextBox(context, session.questData.question); },
                  child: LayoutBuilder(builder: (context, constraints) =>
                      buildQuestionText(context, session.questData.question, constraints.maxWidth))),
              if (session.answerRevealed) Expanded(child: LayoutBuilder(builder: (context, constraints) =>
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
    if (!session.answerRevealed) {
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
    final answer = learningAnswerText(session.questData.correctAnswers);
    return GestureDetector(
        onTap: () { if (truncatedAnswers.contains(answer)) AssTraDialogUtil.showFullTextBox(context, answer, isAnswer: true); },
        child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
                color: const Color.fromRGBO(220, 220, 220, 1),
                border: Border.all(color: Colors.green.shade600, width: 5)),
            height: answerButtonHeight(),
            width: double.infinity,
            child: Center(child: LayoutBuilder(builder: (context, constraints) =>
                buildAnswerText(context, answer, const TextStyle(fontSize: kAnswerFontSize), constraints.maxWidth, answerTextHeight())))));
  }

  /// backwards several keys may share the asked value: all of them are shown, numbered
  String learningAnswerText(List<String> correctAnswers) {
    if (correctAnswers.length == 1) return correctAnswers.single;
    return List.generate(correctAnswers.length, (i) => '${i + 1}. ${correctAnswers[i]}').join(', ');
  }

  void onTell() {
    setState(() => session.answerRevealed = true);
  }

  void onLearningSkip() {
    if (session.questData.actualAnswer != null || (learningSkipLock?.isActive ?? false)) return;
    skipAssociation(session.questData.correctAnswer);
  }

  /// The user rates himself: counts like a correct or a wrong answer in training.
  /// Only for a revealed answer: a second tap on the Correct or Wrong button that is gone already must not rate the new quest.
  void onSelfAssessment(bool answerOk) {
    if (session.questData.actualAnswer != null || ! session.answerRevealed) return;
    session.storeAnswer(answerOk ? session.questData.correctAnswer : '', answerOk: answerOk);
    scheduleNextQuest();
  }

  /// Shows the answer text, cut to [kMaxAnswerLines] lines and marked with [kTruncPrefix]/[kTruncSuffix] if it does not fit.
  /// [maxHeight] is the height inside the button's padding and border: a text that is too tall for it is cut as well, no line sticks out.
  Widget buildAnswerText(BuildContext textContext, String answer, TextStyle baseStyle, double maxWidth, double maxHeight) {
    // measure exactly like the Text widget renders: theme default style, system font scale, text direction
    final defaultStyle = DefaultTextStyle.of(textContext).style;
    final textScaler = MediaQuery.textScalerOf(textContext);
    final textDirection = Directionality.of(textContext);
    bool fits(TextSpan span, int lines) {
      final painter = TextPainter(text: TextSpan(style: defaultStyle, children: [span]),
          textDirection: textDirection, textScaler: textScaler, maxLines: lines)
        ..layout(maxWidth: maxWidth);
      final fitsInBox = !painter.didExceedMaxLines && painter.height <= maxHeight;
      painter.dispose();
      return fitsInBox;
    }
    // up to two lines: same line spacing as the headline, three lines need the tighter spacing to fit the button
    if (fits(TextSpan(style: baseStyle, children: AssTraStringUtil.toAnswerSpans(answer)), 2)) {
      truncatedAnswers.remove(answer);
      return Text.rich(TextSpan(style: baseStyle, children: AssTraStringUtil.toAnswerSpans(answer)), maxLines: 2);
    }
    final style = baseStyle.copyWith(height: kAnswerLineHeight);
    if (fits(TextSpan(style: style, children: AssTraStringUtil.toAnswerSpans(answer)), kMaxAnswerLines)) {
      truncatedAnswers.remove(answer);
      return Text.rich(TextSpan(style: style, children: AssTraStringUtil.toAnswerSpans(answer)), maxLines: kMaxAnswerLines);
    }
    truncatedAnswers.add(answer);

    final markerStyle = style.copyWith(color: style.color ?? Colors.grey.shade600, fontWeight: FontWeight.bold);
    // measured with exactly the spans that are rendered (bold markers are wider), so the suffix always stays visible
    TextSpan spanFor(int length) => TextSpan(style: style, children: [
      TextSpan(text: kTruncPrefix, style: markerStyle),
      ...AssTraStringUtil.toAnswerSpans(answer.substring(0, length).trimRight()),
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
    // even the shortest cut may not fit (very large font, narrow screen): then the whole text is shrunk instead of a line sticking out
    final shortest = spanFor(low);
    if (!fits(shortest, kMaxAnswerLines)) {
      return FittedBox(fit: BoxFit.scaleDown, child: Text.rich(shortest));
    }
    return Text.rich(shortest, maxLines: kMaxAnswerLines);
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
      final fitsInLines = !painter.didExceedMaxLines;
      painter.dispose();
      return fitsInLines;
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
    if (session.isPlaying || session.questData.actualAnswer != null) return;
    if (pressedAnswer != session.questData.correctAnswer) return;
    bool skip = await AssTraDialogUtil.showDecisionBox(context, textExecutionSkipTitle, textExecutionSkipQuestion);
    if (!mounted || session.questData.actualAnswer != null) return;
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
    if (session.questData.actualAnswer != null) return;
    bool canSkip = !session.isPlaying && pressedAnswer == session.questData.correctAnswer;
    AnswerChoice choice = await AssTraDialogUtil.showAnswerBox(context, pressedAnswer,
        canSkip ? textExecutionSkipHint : null);
    if (!mounted || session.questData.actualAnswer != null) return;
    if (choice == AnswerChoice.select) {
      takeAnswer(pressedAnswer);
    } else if (choice == AnswerChoice.skip) {
      skipAssociation(pressedAnswer);
    }
  }

  void skipAssociation(String pressedAnswer) {
    session.skipAssociation(pressedAnswer);
    setState(() {});
    scheduleNextQuest();
  }

  /// the answer was shown for a moment: on with the next quest or with the results
  void startNewQuestOrExit() {
    if (!mounted || session.timeIsUp) return; // left meanwhile, or the results of the race are shown already
    if (resultsShown) { // "Break" was pressed meanwhile: the results are shown already
      nextQuestPending = true;
      return;
    }
    if (session.finishQuest()) {
      navigateToResultPage();
    } else {
      setState((){});
    }
  }

  /// The Break button and the back button of training and learning: a break, not a finish.
  /// The results so far are shown, Back goes on with the training.
  void onPressBreak() {
    navigateToResultPage();
  }

  Widget buildAllLearnedView() {
    var directions = session.getLearnedDirections();
    String infoText = textExecutionAllLearnedMixed;
    if (! directions.backwards) infoText = textExecutionAllLearnedForwards;
    if (! directions.forwards) infoText = textExecutionAllLearnedBackwards;
    var firstField = session.knowledgeFields.elementAt(0);
    var fieldInfoStyle = standardTextStyle.copyWith(color: Colors.black);
    // same headers and knowledge field line as the start page
    return Scaffold(
        appBar: const AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: true),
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
    var directions = session.getLearnedDirections();
    String text = textExecutionResetLearnedMixed;
    if (! directions.backwards) text = textExecutionResetLearnedForwards;
    if (! directions.forwards) text = textExecutionResetLearnedBackwards;
    bool confirmed = await AssTraDialogUtil.showDecisionBox(context, textExecutionResetLearnedTitle, text);
    if (! confirmed) return;
    // the learned state is changed at once, only saving it runs on in the background
    AssTraErrorReporter.inBackground(session.runtime.deleteAssociationsLearnedInDirection(session.knowledgeFields.elementAt(0).id,
        forwards: directions.forwards, backwards: directions.backwards));
    if (! mounted) return;
    var restartedSession = ExecutionSession(session.runtime, knowledgeFields: session.knowledgeFields, execConfig: session.execConfig);
    Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (context) => AssTraExecutionView(session: restartedSession)));
  }

  AssTraExecResultView createDoneWithTrainingView() {
    return AssTraExecResultView(execResult: session.createResult(durationInMillis: 0));
  }

}
