import 'package:asstra/2.manage.knowledge.base/text.manage.knowledge.base.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/common/widgets/asstra_app_bar.dart';
import 'package:asstra/common/widgets/field_display.dart';
import 'package:asstra/common/widgets/string_input.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/widgets/app_main_page.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import 'do.manage.knowledge.base.dart';

class AssTraImportView extends StatefulWidget {
  final KnowledgeField knowledgeField;
  /// the import data has been reversed by the user
  final bool isReversed;

  const AssTraImportView(this.knowledgeField, {this.isReversed = false, super.key});

  @override
  State<AssTraImportView> createState() => _AssTraImportViewState();
}

class _AssTraImportViewState extends State<AssTraImportView> {
  /// follows the backwards question (empty: one-way), can be switched explicitly as well
  late final ValueNotifier<String> type = ValueNotifier(widget.knowledgeField.type);
  /// area, key name and value name are filled in properly: only then the knowledge field can be saved
  late final ValueNotifier<bool> namesValid = ValueNotifier(false);
  /// the questions show the key or the value where <> stands (see [isQuestionValid])
  late final ValueNotifier<bool> questionsValid = ValueNotifier(true);
  // the inputs as the user has them now, reported by the inputs
  late String area = widget.knowledgeField.knowledgeArea;
  late String keyName = widget.knowledgeField.keyName;
  late String valueName = widget.knowledgeField.valueName;
  late String forwardQuestion = widget.knowledgeField.questionTemplateForward;
  late String backwardQuestion = widget.knowledgeField.questionTemplateBackwards;

  @override
  void initState() {
    super.initState();
    updateNamesValid();
    updateQuestionsValid();
  }

  @override
  void dispose() {
    type.dispose();
    namesValid.dispose();
    questionsValid.dispose();
    super.dispose();
  }

  /// the names are written to the export file: not empty, no separator
  void updateNamesValid() {
    namesValid.value = [area, keyName, valueName].every(KnowledgeField.isValidKeyOrValue);
  }

  /// an empty question is replaced by the default one, a question with text must show the key or the value: it has <>
  static bool isQuestionValid(String question) => question.trim().isEmpty || question.contains('<>');

  void updateQuestionsValid() {
    questionsValid.value = isQuestionValid(forwardQuestion) && isQuestionValid(backwardQuestion);
  }

  // the import is possible when the names and the questions are fine
  bool get inputsValid => namesValid.value && questionsValid.value;

  void toggleType() {
    type.value = type.value == KnowledgeFieldType.twoWay.name ? KnowledgeFieldType.oneWay.name : KnowledgeFieldType.twoWay.name;
  }

  @override
  Widget build(BuildContext context) {
    KnowledgeField knowledgeField = widget.knowledgeField;
    String errorText = checkErrorText();
    ValidationResult result = knowledgeField.validate();
    // a format problem shows nothing of the file, ambiguities only the field name
    bool formatProblem = result == ValidationResult.inputError;
    bool ambiguousBothDirections = result == ValidationResult.ambiguousBothDirections;
    bool ambiguousKeys = ! formatProblem && ! ambiguousBothDirections && knowledgeField.isAmbiguousInForwardDirectionOnly();
    bool showAllData = ! formatProblem && ! ambiguousBothDirections && ! ambiguousKeys;
    String title = widget.isReversed ? textImportCheckReversedDataOf : textImportCheckDataOf;

    return Scaffold(
        appBar: const AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: false),
        body: Scaffold(
            appBar: const AssTraAppBar(mainTitle: '', subTitle: textManageKnowledgeTitle, subTitleSubLine: textImportSubtitle, withFlowControlIcon: true),
            body: Scrollbar(child: SingleChildScrollView(child: Column(children: [
              const SizedBox(height: 20),
              if (! formatProblem) ...[
                Text.rich(TextSpan(children: AssTraStringUtil.toMarkdownLineSpans("$title\n*${knowledgeField.importFileName}*", 22)),
                          textAlign: TextAlign.center),
                const SizedBox(height: 20),
                AsstraStringInput(name: 'Area', initValue: knowledgeField.knowledgeArea, required: true,
                                  onChanged: (value) { area = value; updateNamesValid(); }),
                const SizedBox(height: 20),
                AsstraStringInput(name: 'Key Name', initValue: knowledgeField.keyName, required: true,
                                  onChanged: (value) { keyName = value; updateNamesValid(); }),
                const SizedBox(height: 20),
                AsstraStringInput(name: 'Value Name', initValue: knowledgeField.valueName, required: true,
                                  onChanged: (value) { valueName = value; updateNamesValid(); }),
                ValueListenableBuilder<bool>(valueListenable: namesValid, builder: (context, valid, child) => valid
                    ? const SizedBox(height: 20)
                    : const Padding(padding: EdgeInsets.fromLTRB(20, 10, 20, 10),
                        child: Text(textImportNamesInvalid, style: TextStyle(color: Colors.red, fontSize: 16)))),
              ],
              if (showAllData) ...[
                AsstraStringInput(name: 'Forwards Question', initValue: knowledgeField.questionTemplateForward,
                                  onChanged: (value) { forwardQuestion = value; updateQuestionsValid(); }),
                const SizedBox(height: 20),
                AsstraStringInput(name: 'Backwards Question', initValue: knowledgeField.questionTemplateBackwards,
                                  onChanged: (value) { backwardQuestion = value; type.value = KnowledgeField.directionTypeFor(value); updateQuestionsValid(); }),
                ValueListenableBuilder<bool>(valueListenable: questionsValid, builder: (context, valid, child) => valid
                    ? const SizedBox.shrink()
                    : const Padding(padding: EdgeInsets.fromLTRB(20, 10, 20, 10),
                        child: Text(textImportQuestionWithoutPlaceholder, style: TextStyle(color: Colors.red, fontSize: 16)))),
                const SizedBox(height: 10),
                ValueListenableBuilder<String>(valueListenable: type, builder: (context, currentType, child) => Row(children: [
                  Expanded (flex: 80, child: FieldDisplay(textTypeLabel, currentType, standardTextStyle, 170, 30, Colors.white10, '')),
                  Expanded (flex: 20, child: IconButton(onPressed: toggleType,
                      icon: Icon(currentType == KnowledgeFieldType.twoWay.name ? twoWayArrow : oneWayArrow))),
                  ])),
                const SizedBox(height: 20),
                FieldDisplay('# Associations:', knowledgeField.keyValuePairs.length.toString(), standardTextStyle, 170, 30, Colors.white10, ''),
              ] else if (ambiguousKeys) ...[
                ...ambiguousKeysWidgets(),
              ] else ...[
                errorTextWidget(errorText),
              ],
              const SizedBox(height: 30),
              Row(children: [
                const Spacer(),
                if (showAllData && result == ValidationResult.ok) ...[
                  AnimatedBuilder(animation: Listenable.merge([namesValid, questionsValid]), builder: (context, child) => ElevatedButton(
                      onPressed: inputsValid ? () => onPressOk(context) : null,
                      style: okButtonStyle,
                      child: const Text(textMainOkButtonText)
                  )),
                  const Spacer(),
                ],
                if (ambiguousKeys) ...[
                  ElevatedButton(
                      onPressed: () => onPressReverse(context),
                      style: okButtonStyle,
                      child: const Text(textImportReverseButtonText)
                  ),
                  const Spacer(),
                ],
                ElevatedButton(
                    onPressed: () => onPressCancel(context),
                    style: cancelButtonStyle,
                    child: const Text(textMainCancelButtonText)
                ),
                const Spacer()
              ]),
              const SizedBox(height: 20),
              if (showAllData && errorText != '-') ...[
                errorTextWidget(errorText),
                const SizedBox(height: 20)
              ],
            ],)
            ))
        ));
  }

  /// explanation, the lines of an ambiguous key as found in the file (red) and as they are after reversing (green)
  List<Widget> ambiguousKeysWidgets() {
    var keyExample = widget.knowledgeField.ambiguousKeyExample!;
    const exampleStyle = TextStyle(fontWeight: FontWeight.bold, fontSize: 22);
    return [
      const Padding(padding: messageMargin,
          child: Text(textImportAmbiguousKeys, style: TextStyle(fontSize: 22), textAlign: TextAlign.center)),
      const SizedBox(height: 20),
      Padding(padding: messageMargin,
          child: Text(keyExample.value.map((value) => '${keyExample.key} # $value').join('\n'),
                      style: exampleStyle.copyWith(color: Colors.red), textAlign: TextAlign.center)),
      const SizedBox(height: 20),
      Padding(padding: messageMargin,
          child: Text(keyExample.value.map((value) => '$value # ${keyExample.key}').join('\n'),
                      style: exampleStyle.copyWith(color: Colors.green.shade700), textAlign: TextAlign.center)),
    ];
  }

  static const messageMargin = EdgeInsets.symmetric(horizontal: 16);

  Widget errorTextWidget(String text) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(padding: messageMargin,
          child: Text(text, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 22))),
    );
  }

  String checkErrorText() {
    ValidationResult result = widget.knowledgeField.validate();
    if (result == ValidationResult.inputError) {
      return inputErrorText();
    }
    if (result == ValidationResult.ambiguousBothDirections) {
      return ambiguityErrorText();
    }
    if (result == ValidationResult.tooFewElements) {
      return textImportTooViewAssociations;
    }
    return '-';
  }

  /// why the file cannot be used: it could not be read, or it has lines which are no associations
  String inputErrorText() {
    var error = widget.knowledgeField.importError;
    if (error != null) return error;
    var lines = widget.knowledgeField.invalidLineNumbers;
    String text = textImportInvalidLine.replaceFirst('<N>', lines.first.toString());
    if (lines.length > 1) text += ' ${textImportInvalidLinesMore.replaceFirst('<N>', (lines.length - 1).toString())}';
    return text;
  }

  String ambiguityErrorText() {
    var keyExample = widget.knowledgeField.ambiguousKeyExample!;
    var valueExample = widget.knowledgeField.ambiguousValueExample!;
    return textImportAmbiguousBothDirections
        .replaceFirst('<KV>', keyExample.value.join("', '"))
        .replaceFirst('<K>', keyExample.key)
        .replaceFirst('<VK>', valueExample.value.join("', '"))
        .replaceFirst('<V>', valueExample.key);
  }

  // shows the reversed import data including the current inputs for checking, the import itself still needs OK
  void onPressReverse(BuildContext context) {
    KnowledgeField reversed = widget.knowledgeField.reversed(area: area,
                                                             keyName: keyName, valueName: valueName,
                                                             questionForward: forwardQuestion, questionBackwards: backwardQuestion);
    Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (context) => AssTraImportView(reversed, isReversed: true)));
  }

  // back to the app main page, which still shows the knowledge management overview
  void onPressCancel(BuildContext context) {
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  Future<void> onPressOk(BuildContext context) async {
    if (! inputsValid) return;
    KnowledgeField newKnowledgeField = KnowledgeField(area.trim(),
                                                      keyName.trim(), valueName.trim(),
                                                      type.value,
                                                      forwardQuestion, backwardQuestion);
    widget.knowledgeField.keyValuePairs.forEach((key, value) {newKnowledgeField.addKeyValuePair(key, value);});
    var knownField = appRuntimeData.findKnowledgeFieldLike(newKnowledgeField);
    if (knownField == null) {
      if (await AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.saveKnowledgeField(newKnowledgeField)) && context.mounted) {
        appMainPage.goToDefaultPage(context);
      }
      return;
    }

    String message = textDialogNewKnowledgeFieldOverwritten.replaceFirst("<XY>", newKnowledgeField.getName());
    bool overwrite = await AssTraDialogUtil.showDecisionBox(context, textDialogOverwriteTitle, message);
    if (!context.mounted) return;
    // the data replaces the known one in place: its learned state, errors and hall of fame stay
    if (overwrite && ! await AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.replaceKnowledgeField(knownField.id, newKnowledgeField))) return;
    if (context.mounted) appMainPage.goToDefaultPage(context);
  }

}
