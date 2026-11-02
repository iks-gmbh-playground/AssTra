import 'package:asstra/5.change.configuration/text.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/widgets/app_main_page.dart';
import 'package:asstra/common/widgets/integer_input.dart';
import 'package:flutter/material.dart';
import '../common/widgets/asstra_app_bar.dart';
import 'do.configuration.dart';

class AssTraConfigView extends StatefulWidget {

  final AssTraConfig appConfigData;

  const AssTraConfigView(this.appConfigData, {super.key});

  @override
  State<AssTraConfigView> createState() => _AssTraConfigViewState();
}

class _AssTraConfigViewState extends State<AssTraConfigView> {
  // the values as the user has set them, the inputs report every change
  late int millisToWait = widget.appConfigData.getMillisToWaitForNewQuest();
  late int learnLimit = widget.appConfigData.getNumberOfCorrectAnswersToJudgeLearned();
  late int errorRateLimit = widget.appConfigData.getErrorRateLimitForHighScores();
  late int answersInQuest = widget.appConfigData.getNumberOfAnswersInQuest();

  _AssTraConfigViewState();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: const AssTraAppBar(mainTitle: '', subTitle: textConfigTitle, subTitleSubLine: '', withFlowControlIcon: false),
        body: getInternalScaffold()
    );
  }

  Widget getInternalScaffold() {
    const buttonColor = Colors.grey;

    return Scaffold(body:
      Padding(
        padding: const EdgeInsets.all(15),
        child: SingleChildScrollView(child: Column(
          children: [
            Center(child: AssTraStringUtil.markdownStringToSizedText18(textConfigMillisToWait)),
            IntegerInput(magnitude: 2,
                         initValue: millisToWait,
                         buttonColor: buttonColor,
                         minValue: 100,
                         maxValue: 9000,
                         onChanged: (value) { millisToWait = value; }),
            const SizedBox(height: 15),
            Center(child: AssTraStringUtil.markdownStringToSizedText18(textConfigLearnedLimit)),
            IntegerInput(magnitude: 1,
                         initValue: learnLimit,
                         buttonColor: buttonColor,
                         minValue: 1,
                         maxValue: 9,
                         onChanged: (value) { learnLimit = value; }),
            const SizedBox(height: 15),
            Center(child: AssTraStringUtil.markdownStringToSizedText18(textConfigErrorRateLimit)),
            IntegerInput(magnitude: 2,
                         initValue: errorRateLimit,
                         buttonColor: buttonColor,
                         minValue: 0,
                         maxValue: 50,
                         onChanged: (value) { errorRateLimit = value; }),
            const SizedBox(height: 15),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
              Flexible(child: AssTraStringUtil.markdownStringToSizedText18(textConfigAnswersInQuest)),
              IconButton(onPressed: () => AssTraDialogUtil.showInfoBox(context, textConfigAnswersInQuestInfoTitle, textConfigAnswersInQuestHelpText),
                  icon: const Icon(infoIcon, color: infoIconColor))
            ]),
            IntegerInput(magnitude: 1,
                         initValue: answersInQuest,
                         buttonColor: buttonColor,
                         minValue: minAnswersInQuestAllowed,
                         maxValue: maxAnswersInQuestAllowed,
                         onChanged: (value) { answersInQuest = value; }),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.bottomCenter,
              child: ElevatedButton(onPressed: onPressSave,
                  style: okButtonStyle,
                  child: const Text(textConfigSaveButton)
              ),
            )
          ],
        ))
      )
    );
  }

  Future<void> onPressSave() async {
    widget.appConfigData.setErrorRateLimitForHighScores(errorRateLimit);
    widget.appConfigData.setNumberOfAnswersInQuest(answersInQuest);
    widget.appConfigData.setMillisToWaitForNewQuest(millisToWait);
    widget.appConfigData.setNumberOfCorrectAnswersToJudgeLearned(learnLimit);
    // a failure is shown and the page stays
    if (! await AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.saveConfig(widget.appConfigData))) return;

    if (mounted) appMainPage.goToDefaultPage(context);
  }
}
