import 'dart:async';

import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:flutter/material.dart';

import '../../text.main.dart';
import '../asstra.constants.dart';

enum AnswerChoice { back, select, skip }

class AssTraDialogUtil {
  /// Shows the full [answer] text; [skipHint] != null offers the additional "Skip" button.
  static Future<AnswerChoice> showAnswerBox(BuildContext context, String answer, String? skipHint) async {
    AnswerChoice? choice = await showDialog<AnswerChoice>(context: context, builder: (context) => AlertDialog(
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(style: const TextStyle(fontSize: 20), children: AssTraStringUtil.toAnswerSpans(answer))),
        if (skipHint != null) Padding(padding: const EdgeInsets.only(top: 16), child: Text(skipHint, style: const TextStyle(fontSize: 13, color: Colors.grey))),
      ])),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        Row(children: [
          Expanded(child: _answerButton("Back", Colors.blue.shade700, AnswerChoice.back, context)),
          const SizedBox(width: 8),
          Expanded(child: _answerButton("Select", Colors.orange.shade700, AnswerChoice.select, context)),
          if (skipHint != null) ...[
            const SizedBox(width: 8),
            Expanded(child: _answerButton("Skip", Colors.green.shade700, AnswerChoice.skip, context)),
          ],
        ]),
      ],
    ));
    return choice ?? AnswerChoice.back;
  }

  static Widget _answerButton(String label, Color color, AnswerChoice choice, BuildContext context) {
    return _dialogButton(label, color, () => Navigator.pop(context, choice));
  }

  /// [onPressed] == null shows the button disabled
  static Widget _dialogButton(String label, Color color, VoidCallback? onPressed) {
    return ElevatedButton(
        style: ElevatedButton.styleFrom(foregroundColor: Colors.white, backgroundColor: color, padding: const EdgeInsets.symmetric(horizontal: 4)),
        onPressed: onPressed,
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))));
  }

  /// Shows key and value of the association at [startIndex]; "<" and ">" browse through [associations], "Back" closes.
  static void showAssociationBrowserBox(BuildContext context, List<MapEntry<String, String>> associations, int startIndex) {
    int index = startIndex;
    showDialog<void>(context: context, builder: (context) => StatefulBuilder(builder: (context, setState) => AlertDialog(
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(associations[index].key, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        Text(associations[index].value, style: const TextStyle(fontSize: 22)),
      ])),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        Row(children: [
          Expanded(child: _dialogButton("<", Colors.orange.shade700, index == 0 ? null : () => setState(() => index--))),
          const SizedBox(width: 8),
          Expanded(child: _dialogButton("Back", Colors.blue.shade700, () => Navigator.pop(context))),
          const SizedBox(width: 8),
          Expanded(child: _dialogButton(">", Colors.orange.shade700, index == associations.length - 1 ? null : () => setState(() => index++))),
        ]),
      ],
    )));
  }

  /// Shows the complete [text] (markdown) with a single "Back" button.
  /// [isAnswer]: the text is an answer, formatted as in the answer buttons
  static void showFullTextBox(BuildContext context, String text, {bool isAnswer = false}) {
    showDialog<void>(context: context, builder: (context) => AlertDialog(
      content: SingleChildScrollView(child: isAnswer
          ? Text.rich(TextSpan(style: const TextStyle(fontSize: 22), children: AssTraStringUtil.toAnswerSpans(text)))
          : AssTraStringUtil.markdownStringToSizedText22(text)),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [Row(children: [Expanded(child: _answerButton("Back", Colors.blue.shade700, AnswerChoice.back, context))])],
    ));
  }

  static void showInfoBox(BuildContext context, String title, String text) {
    showInfoBoxWithCallback(context, title, text, () {});
  }

  static void showInfoBoxWithCallback(BuildContext context, String title, String text, Function onClick) {
    showDialog<void>(context: context, builder: (context) => AlertDialog(
      title: Row(children: <Widget>[const Icon(infoIcon, color: infoIconColor), Expanded(child: Text('  $title', overflow: TextOverflow.ellipsis))]),
      content: SingleChildScrollView(child: AssTraStringUtil.markdownStringToSizedText16(text)),
      actions: [TextButton(
        child: const Text("Close", style: TextStyle(fontSize: 18, color: infoIconColor)),
        onPressed: () => {Navigator.pop(context), onClick()},
      )],
    ));
  }

  static void showProblemBox(BuildContext context, String title, String text) {
    unawaited(showProblemBoxAndWait(context, title, text));
  }

  /// like [showProblemBox], the future completes when the box is closed
  static Future<void> showProblemBoxAndWait(BuildContext context, String title, String text) {
    return showDialog<void>(context: context, builder: (context) => AlertDialog(
      title: Row(children: <Widget>[const Icon(infoIcon, color: problemIconColor), Expanded(child: Text('  $title', overflow: TextOverflow.ellipsis))]),
      content: AssTraStringUtil.markdownStringToSizedText16(text),
      actions: [TextButton(
        child: const Text("Close", style: TextStyle(fontSize: 18, color: problemIconColor)),
        onPressed: () => {Navigator.pop(context)},
      )],
    ));
  }

  /// Runs [save] and waits for it, so an error is not lost: it is logged and shown. Returns whether everything was saved.
  static Future<bool> saveOrShowProblem(BuildContext context, Future<void> Function() save) async {
    try {
      await save();
      return true;
    } catch (exception, stackTrace) {
      debugPrint('Saving failed: $exception\n$stackTrace');
      if (context.mounted) showProblemBox(context, textSaveFailedTitle, textSaveFailedMessage);
      return false;
    }
  }

  static Future<bool> showDecisionBox(BuildContext context, String title, String text) async {
    bool? toReturn = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Row(children: <Widget>[const Icon(warningIcon, color: warningIconColor), Expanded(child: Text('  $title', overflow: TextOverflow.ellipsis))]),
      content: AssTraStringUtil.markdownStringToSizedText16(text),
      actions: [TextButton(
        child: Container(decoration: const BoxDecoration(color: warningIconColor), width: 110, alignment: Alignment.center, child: const Text("Yes, do it!", style: TextStyle(fontSize: 18, color: Colors.white))),
        onPressed: () => {Navigator.pop(context, true)},
      ), TextButton(
        child: const Text("No, cancel.", style: TextStyle(fontSize: 18, color: infoIconColor)),
        onPressed: () => {Navigator.pop(context, false)},
      )],
    ));
    return toReturn ?? false; // dismissed by tapping outside or "Back"
  }

}