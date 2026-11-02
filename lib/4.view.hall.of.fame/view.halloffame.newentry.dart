import 'package:animated_text_kit/animated_text_kit.dart';
import 'package:asstra/4.view.hall.of.fame/text.halloffame.dart';
import 'package:asstra/4.view.hall.of.fame/view.halloffame.highscores.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/text.main.dart';
import 'package:asstra/common/widgets/string_input.dart';
import 'package:flutter/material.dart';

import '../1.library.train.and.play/do.train_and_play.dart';
import '../common/widgets/asstra_app_bar.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/widgets/app_main_page.dart';
import 'do.halloffame.dart';

class AssTraHallOfFameNewEntryView extends StatefulWidget {
  final ExecResult execResult;

  const AssTraHallOfFameNewEntryView( {
    required this.execResult,
    super.key
  });

  @override
  State<AssTraHallOfFameNewEntryView> createState() => _AssTraHallOfFameNewEntryViewState();
}

class _AssTraHallOfFameNewEntryViewState extends State<AssTraHallOfFameNewEntryView> {
  // the name of the entry, and whether "OK" leads to the hall of fame (true) or to the main page (false)
  String newEntryFor = 'Me';
  bool navigateToHallOfFame = true;

  _AssTraHallOfFameNewEntryViewState();

  /// This page stays on the navigation stack after "OK", so "Back" and another "OK" must not save the result again.
  bool entrySaved = false;
  /// the entry is being written: another "OK" meanwhile must not navigate a second time
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    int place = 1 + HallOfFameEntry.findIndex(appRuntimeData.appHallOfFameData[getHallOfFameKey()]!, widget.execResult.questsOk, widget.execResult.questsDone, widget.execResult.durationInMillis);

    return Scaffold(appBar: const AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: false),
                    body: Scaffold(
        appBar: AssTraAppBar(mainTitle: '', subTitle: textHallOfFameTitle, subTitleSubLine: appRuntimeData.hallOfFameListTitle(getHallOfFameKey()), withFlowControlIcon: false),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              const SizedBox(height: 30),
              Align(
                  alignment: Alignment.topCenter,
                  child: AnimatedTextKit(
                    animatedTexts: [
                      WavyAnimatedText(textHallOfFameCongratsText, textStyle: animatedTextStyle),
                      ColorizeAnimatedText(textHallOfFameQualifiedText, textStyle: animatedTextStyle, colors: animatedColors)
                    ],
                    isRepeatingAnimation: false,
                  ),
              ),
              const SizedBox(height: 30),
              Align(
                  alignment: Alignment.topLeft,
                  child: AssTraStringUtil.markdownStringToSizedText22(textHallOfFameNewentryPlace.replaceFirst('XY', place.toString()))
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.topLeft,
                child: AssTraStringUtil.markdownStringToSizedText22(textHallOfFameNewentryScore.replaceFirst('XY', widget.execResult.questsOk == widget.execResult.questsDone ? widget.execResult.questsOk.toString() : '${widget.execResult.questsOk}/${widget.execResult.questsDone}'))
              ),
              const SizedBox(height: 10),
              Align(
                  alignment: Alignment.topLeft,
                  child: AssTraStringUtil.markdownStringToSizedText22(textHallOfFameNewentryTimeNeeded.replaceFirst('XY', AssTraStringUtil.millisToDurationString(widget.execResult.durationInMillis)))
              ),
              const SizedBox(height: 40),
              AsstraStringInput(
                      name: textHallOfFameInputLabel,
                      initValue: newEntryFor,
                      onChanged: onChanged
              ),
              const SizedBox(height: 40),
              Align(
                  alignment: Alignment.bottomCenter,
                  child: ElevatedButton(
                      onPressed:() => onPressSkipHighScores(context),
                      style: navigateToHallOfFame ?
                                    ElevatedButton.styleFrom(foregroundColor: Colors.black,
                                                             backgroundColor: Colors.grey) :
                                    ElevatedButton.styleFrom(foregroundColor: Colors.white,
                                               backgroundColor: Colors.orange),
                      child: const Text(textToHallOfFameToggleButtonText, style: TextStyle(fontSize: 18))
                  )
              ),
              const SizedBox(height: 20),
              Align(
                  alignment: Alignment.bottomCenter,
                  child: ElevatedButton(
                      onPressed: isNameGiven() ? () => onPressOK(context) : null, // no entry without a name
                      style: isNameGiven() ? okButtonStyle : deactivatedButtonStyle,
                      child: const Text(textMainOkButtonText)
                  )
              )
            ],
          ),
        ))
    );
  }

  bool isNameGiven() => newEntryFor.trim().isNotEmpty;

  Future<void> onPressOK(BuildContext context) async {
    String hallOfFameKey = getHallOfFameKey();
    List<HallOfFameEntry>? savedHighscores = appRuntimeData.appHallOfFameData[hallOfFameKey];
    if (savedHighscores == null || saving || ! isNameGiven()) return;

    if (!entrySaved) {
      entrySaved = true;
      List<HallOfFameEntry> currentHighscores = HallOfFameEntry.sort(savedHighscores); // best first: the worst entries are the last ones
      while (currentHighscores.length >= appRuntimeData.appConfigData.getNumberOfEntriesInHighscoreList()) {
        currentHighscores.removeLast();
      }

      HallOfFameEntry newEntry = HallOfFameEntry(widget.execResult.questsOk, newEntryFor.trim(), AssTraStringUtil.createTimestampAsString(), widget.execResult.durationInMillis, widget.execResult.execConfig.directionMode.name, widget.execResult.questsDone);
      currentHighscores.add(newEntry);
      // a failure to write it is shown and the page stays; the entry is in the memory already, another OK leaves the page
      saving = true;
      bool saved = await AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.saveHallOfFameHighscoreList(hallOfFameKey, currentHighscores));
      saving = false;
      if (! saved || ! context.mounted) return;
    }

    if (navigateToHallOfFame) {
      Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (context) => AssTraHallOfFameHighScoreView(highScoreListKey: hallOfFameKey, withBackButton: false))
      );
    } else {
      appMainPage.goToDefaultPage(context);
    }
  }

  void onChanged(String value) {
    newEntryFor = value;
    setState(() {});
  }

  void onPressSkipHighScores(BuildContext context) {
    navigateToHallOfFame = ! navigateToHallOfFame;
    setState(() {});
  }

  /// the id of the knowledge field, the name of the knowledge area if several knowledge fields were played
  String getHallOfFameKey() {
    if (widget.execResult.knowledgeFields.length > 1) return widget.execResult.knowledgeFields.elementAt(0).knowledgeArea;
    return widget.execResult.knowledgeFields.elementAt(0).id;
  }

}