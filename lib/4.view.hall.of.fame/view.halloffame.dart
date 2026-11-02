import 'package:asstra/4.view.hall.of.fame/text.halloffame.dart';
import 'package:asstra/4.view.hall.of.fame/view.halloffame.highscores.dart';
import 'package:asstra/4.view.hall.of.fame/view.halloffame.newentry.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/common/widgets/asstra_app_bar.dart';
import 'package:asstra/app.runtime.dart';
import 'package:flutter/material.dart';

import '../1.library.train.and.play/do.train_and_play.dart';
import '../common/widgets/string_input.dart';
import '../text.main.dart';

/// Entry point for all subviews of this component
class AssTraHallOfFameView extends StatefulWidget {
  /// the id of a knowledge field or the name of a knowledge area, empty: choose a list
  final String highScoreListKey;
  final String newEntryFor;
  final ExecResult execResult;

  const AssTraHallOfFameView( {required this.highScoreListKey,
                               required this.newEntryFor,
                               required this.execResult,
                               super.key});

  @override
  State<AssTraHallOfFameView> createState() => _AssTraHallOfFameViewState();
}

class _AssTraHallOfFameViewState extends State<AssTraHallOfFameView> {
  /// the keys of the lists with entries: ids of knowledge fields, names of knowledge areas
  List<String> highScoreListList = List.empty(growable: true);
  List<String> currentDisplayList = List.empty(growable: true);

  _AssTraHallOfFameViewState();

  String titleOf(String highScoreListKey) => appRuntimeData.hallOfFameListTitle(highScoreListKey);

  /// Evaluated on every (re-)opening, because the page widget itself is created only once at app start.
  @override
  void initState() {
    super.initState();
    var fieldList = appRuntimeData.getAllKnowledgeFields().map((field) => field.id).toList(growable: true);
    highScoreListList.addAll(fieldList);
    highScoreListList.addAll(appRuntimeData.getKnowledgeAreas());
    highScoreListList.removeWhere((key) => appRuntimeData.appHallOfFameData[key]?.isNotEmpty != true);
    highScoreListList.sort((a, b) => AssTraStringUtil.abcCompare(titleOf(a), titleOf(b)));
    currentDisplayList.addAll(highScoreListList);
  }

  @override
  Widget build(BuildContext context) {
    Widget internalScaffhold;
    if (widget.highScoreListKey != '') {
      if (widget.newEntryFor == '') {
        internalScaffhold = AssTraHallOfFameNewEntryView(execResult: widget.execResult);
      } else {
        internalScaffhold = AssTraHallOfFameHighScoreView(highScoreListKey: widget.highScoreListKey, withBackButton: true);
      }
    } else {
      internalScaffhold = getInternalScaffoldChooseKnowledgeField(context);
    }

    return Scaffold(
        body: Center(child: internalScaffhold)
    );
  }

  Scaffold getInternalScaffoldChooseKnowledgeField(BuildContext context) {

    if (highScoreListList.isEmpty) {
      return Scaffold(
          appBar: const AssTraAppBar(mainTitle: '', subTitle: textHallOfFameTitle, subTitleSubLine: '', withFlowControlIcon: true),
          body: Container(
              alignment: Alignment.center,
              child: const Text(textHallOfFameNoHighScoresYet, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold))
          ));
    }

    bool showSearchField = highScoreListList.length > appRuntimeData.appConfigData.getMinListSizeToShowSearchField();

    return Scaffold(
        appBar: const AssTraAppBar(mainTitle: '', subTitle: textHallOfFameTitle, subTitleSubLine: '', withFlowControlIcon: true),
        body: Column(children: <Widget>[
          Visibility(visible: showSearchField, child: const SizedBox(height: 10)),
          Visibility(visible: showSearchField, child: Row(children: [
            const SizedBox(width: 5),
            const Icon(searchIcon, size: 44),
            const SizedBox(width: 5),
            Expanded(child: AsstraStringInput(name: textKeyOrValue, initValue: '', onChanged: (value) => {applySearchFilter(value, context)})),
            const SizedBox(width: 10),
          ])),
          Visibility(visible: showSearchField, child: const SizedBox(height: 10)),

          Expanded(child: Align(
              alignment: Alignment.topCenter,
              child: ListView.builder(
                  itemCount: currentDisplayList.length,
                  itemBuilder: (BuildContext context, int index) {
                    return Container(
                        height: 50,
                        decoration: BoxDecoration(
                            color: const Color.fromRGBO(220, 220, 220, 1),
                            border: Border.all(
                                color: Colors.purple,
                                width: 1
                            )
                        ),
                        child: InkWell(
                            onTap: () {
                              onChangedPressed(context, currentDisplayList.elementAt(index));
                            },
                            splashColor: const Color.fromRGBO(0, 255, 0, 1),
                            radius: 25,
                            child: Row(
                              mainAxisSize: MainAxisSize.max,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Expanded(child: Center(
                                    child: Text(titleOf(currentDisplayList.elementAt(index)),
                                        overflow: TextOverflow.ellipsis,
                                        style: standardTextStyle))),
                              ],
                            )
                        )
                    );
                  }
              )
          ))
        ])
    );
  }

  void onChangedPressed(BuildContext context, String highScoreListKey) {
    Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (context) => AssTraHallOfFameHighScoreView(highScoreListKey: highScoreListKey, withBackButton: true))
    );
  }

  void applySearchFilter(String value, BuildContext context) {
    currentDisplayList.clear();
    if (value.trim().isEmpty) {
      currentDisplayList.addAll(highScoreListList);
    } else {
      var matches = highScoreListList.where((key) => titleOf(key).contains(value)).toList();
      currentDisplayList.addAll(matches);
    }
    setState(() {});
  }

}