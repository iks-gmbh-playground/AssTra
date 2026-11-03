import 'package:asstra/1.library.train.and.play/texts/text.errors.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import '../common/widgets/asstra_app_bar.dart';
import 'do.train_and_play.dart';

/// associations as key-value table: the ones answered wrong in the last execution,
/// or, with [onOk], the old errors to be removed after confirmation
class AssTraErrorListView extends StatelessWidget {
  static const style = TextStyle(fontSize: 20);
  static const rowHeight = 50.0;
  static const bkColor1 = Colors.white;
  static const bkColor2 = Color.fromRGBO(222, 222, 222, 1);

  final List<WrongAssociation> wrongAssociations;
  /// null: "Your Errors (`<number of errors>`)"
  final String? subTitle;
  /// != null asks for a confirmation: the green "OK, remove!" button, and "Cancel" instead of "Back"
  final void Function(BuildContext context)? onOk;

  const AssTraErrorListView({required this.wrongAssociations, this.subTitle, this.onOk, super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: const AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: false),
        body: Scaffold(
            appBar: AssTraAppBar(mainTitle: '', subTitle: subTitle ?? '$textErrorsSubtitle (${wrongAssociations.length})', subTitleSubLine: textErrorsSubtitleSubLine, withFlowControlIcon: false),
            body: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(children: <Widget>[
                  createRow(textErrorsColumnKey, textErrorsColumnValue, Theme.of(context).colorScheme.tertiary, const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  Expanded(child: ListView.builder(
                      itemCount: wrongAssociations.length,
                      itemBuilder: (BuildContext context, int index) {
                        var association = wrongAssociations[index];
                        return InkWell(
                            onTap: () => AssTraDialogUtil.showAssociationBrowserBox(context, toEntries(), index),
                            splashColor: const Color.fromRGBO(0, 255, 0, 1),
                            child: createRow(association.key, association.value, index.isEven ? bkColor1 : bkColor2, style,
                                direction: association.reversed ? textErrorsDirectionBackwards : textErrorsDirectionForwards));
                      })),
                  const SizedBox(height: 20),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                    ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: cancelButtonStyle,
                        child: Text(onOk != null ? textErrorsCancelButton : textErrorsBackButton)),
                    if (onOk != null) ...[
                      const SizedBox(width: 20),
                      ElevatedButton(
                          onPressed: () => onOk!(context),
                          style: okButtonStyle,
                          child: const Text(textErrorsOkButton)),
                    ],
                  ]),
                ])
            )
        )
    );
  }

  Widget createRow(String key, String value, Color color, TextStyle textStyle, {String direction = ''}) {
    return Container(
        height: rowHeight,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(color: color, border: Border.all(color: Colors.purple, width: 1)),
        child: Row(children: <Widget>[
          Expanded(child: Text(key, overflow: TextOverflow.ellipsis, style: textStyle)),
          // separates the key and the value column, the arrow tells the direction the association was answered wrong in
          const VerticalDivider(width: 1, thickness: 1, color: Colors.purple),
          SizedBox(width: 30, child: Center(child: Text(direction, style: textStyle))),
          const VerticalDivider(width: 1, thickness: 1, color: Colors.purple),
          Expanded(child: Text(value, overflow: TextOverflow.ellipsis, style: textStyle)),
        ]));
  }

  List<MapEntry<String, String>> toEntries() {
    return wrongAssociations.map((e) => MapEntry(e.key, e.value)).toList();
  }
}
