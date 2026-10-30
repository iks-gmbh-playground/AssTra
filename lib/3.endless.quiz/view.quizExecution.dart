import 'package:asstra/1.library.train.and.play/do.execution.dart';
import 'package:asstra/1.library.train.and.play/do.train_and_play.dart';
import 'package:asstra/1.library.train.and.play/view.3execution.dart';
import 'package:asstra/app.runtime.dart';
import 'package:flutter/material.dart';

import '../common/asstra.constants.dart';
import 'do.endlessquiz.dart';

/// introducing view for "train and play"
class AssTraEndlessQuizView extends StatefulWidget {

  const AssTraEndlessQuizView( {super.key});

  @override
  State<AssTraEndlessQuizView> createState() => _EndlessQuizState();
}

class _EndlessQuizState extends State<AssTraEndlessQuizView> {
  late final ExecutionSession session;

  @override
  void initState() {
    super.initState();
    if (EndlessQuiz.resetSeriesIfObsolete(appRuntimeData.endlessQuizData)) {
      appRuntimeData.saveEndlessQuizData(appRuntimeData.endlessQuizData);
    }
    session = ExecutionSession(appRuntimeData, knowledgeFields: appRuntimeData.knowledgeFields,
                               execConfig: PlayingConfig(DirectionMode.mixed, PlayingMode.endlessQuiz, -1));
  }

  @override
  Widget build(BuildContext context) {
    return AssTraExecutionView(session: session);
  }

}
