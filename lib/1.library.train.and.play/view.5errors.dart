import 'package:asstra/1.library.train.and.play/texts/text.errors.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import '../common/widgets/AssTraAppBar.dart';
import 'do.train_and_play.dart';

/// associations as key-value table: the ones answered wrong in the last execution,
/// or, with [onOk], the old errors to be removed after confirmation
class AssTraErrorListView extends StatelessWidget {
  static const style = TextStyle(fontSize: 20);
  static const rowHeight = 50.0;
  static const bkColor1 = Colors.white;
  static const bkColor2 = Color.fromRGBO(222, 222, 222, 100);

  final List<WrongAssociation> wrongAssociations;
  /// null: "Your Errors (<number of errors>)"
  final String? subTitle;
  /// != null offers the additional green "OK" button
  final void Function(BuildContext context)? onOk;

  const AssTraErrorListView({required this.wrongAssociations, this.subTitle, this.onOk, super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: false),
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
                            splashColor: const Color.fromRGBO(0, 255, 0, 100),
                            child: createRow(association.key, association.value, index.isEven ? bkColor1 : bkColor2, style));
                      })),
                  const SizedBox(height: 20),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                    ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: cancelButtonStyle,
                        child: const Text(textErrorsBackButton)),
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

  Widget createRow(String key, String value, Color color, TextStyle textStyle) {
    return Container(
        height: rowHeight,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(color: color, border: Border.all(color: Colors.purple, width: 1)),
        child: Row(children: <Widget>[
          Expanded(child: Text(key, overflow: TextOverflow.ellipsis, style: textStyle)),
          // separates the key and the value column
          const VerticalDivider(width: 11, thickness: 1, color: Colors.purple),
          Expanded(child: Text(value, overflow: TextOverflow.ellipsis, style: textStyle)),
        ]));
  }

  List<MapEntry<String, String>> toEntries() {
    return wrongAssociations.map((e) => MapEntry(e.key, e.value)).toList();
  }
}
