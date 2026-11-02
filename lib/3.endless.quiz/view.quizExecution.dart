import 'package:asstra/1.library.train.and.play/do.execution.dart';
import 'package:asstra/1.library.train.and.play/do.train_and_play.dart';
import 'package:asstra/1.library.train.and.play/view.3execution.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:flutter/material.dart';

import '../common/asstra.constants.dart';
import 'do.endlessquiz.dart';
import 'text.endlessquiz.dart';

/// introducing view for "train and play"
class AssTraEndlessQuizView extends StatefulWidget {

  const AssTraEndlessQuizView( {super.key});

  @override
  State<AssTraEndlessQuizView> createState() => _EndlessQuizState();
}

class _EndlessQuizState extends State<AssTraEndlessQuizView> {
  /// null without knowledge fields: there is nothing to ask
  ExecutionSession? session;

  @override
  void initState() {
    super.initState();
    if (appRuntimeData.knowledgeFields.isEmpty) return;
    if (EndlessQuiz.resetSeriesIfObsolete(appRuntimeData.endlessQuizData)) {
      AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.saveEndlessQuizData(appRuntimeData.endlessQuizData));
    }
    session = ExecutionSession(appRuntimeData, knowledgeFields: appRuntimeData.knowledgeFields,
                               execConfig: PlayingConfig(DirectionMode.mixed, PlayingMode.endlessQuiz, -1));
  }

  @override
  Widget build(BuildContext context) {
    var sessionToPlay = session;
    if (sessionToPlay == null) {
      return const Center(child: Padding(padding: EdgeInsets.all(24),
          child: Text(textEndlessQuizNoKnowledge, textAlign: TextAlign.center, style: TextStyle(fontSize: 20))));
    }
    return AssTraExecutionView(session: sessionToPlay);
  }

}
