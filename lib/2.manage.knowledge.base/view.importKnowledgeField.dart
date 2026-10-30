import 'package:asstra/2.manage.knowledge.base/text.manage.knowledge.base.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/common/widgets/AssTraAppBar.dart';
import 'package:asstra/common/widgets/FieldDisplay.dart';
import 'package:asstra/common/widgets/StringInput.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/widgets/AppMainPage.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import 'do.manage.knowledge.base.dart';

class AssTraImportView extends StatelessWidget {
  late KnowledgeField knowledgeField;
  late AsstraStringInput areaNameInput;
  late AsstraStringInput keyNameInput;
  late AsstraStringInput valueNameInput;
  late AsstraStringInput forwardQuestionInput;
  late AsstraStringInput backwardQuestionInput;
  /// follows the backwards question (empty: one-way), can be switched explicitly as well
  final ValueNotifier<String> type = ValueNotifier(KnowledgeFieldType.oneWay.name);
  /// the import data has been reversed by the user
  final bool isReversed;

  AssTraImportView(this.knowledgeField, {this.isReversed = false, super.key}) {
    setKnowledgeField(knowledgeField);
  }

  setKnowledgeField(KnowledgeField aKnowledgeField) {
    knowledgeField = aKnowledgeField;
    type.value = knowledgeField.type;
    areaNameInput = AsstraStringInput(name: 'Key Name', initValue: knowledgeField.knowledgeArea);
    keyNameInput = AsstraStringInput(name: 'Key Name', initValue: knowledgeField.keyName);
    valueNameInput = AsstraStringInput(name: 'Value Name', initValue: knowledgeField.valueName);
    forwardQuestionInput = AsstraStringInput(name: 'Forwards Question', initValue: knowledgeField.questionTemplateForward);
    backwardQuestionInput = AsstraStringInput(name: 'Backwards Question', initValue: knowledgeField.questionTemplateBackwards,
                                              onChanged: (value) => type.value = KnowledgeField.directionTypeFor(value));
  }

  void toggleType() {
    type.value = type.value == KnowledgeFieldType.twoWay.name ? KnowledgeFieldType.oneWay.name : KnowledgeFieldType.twoWay.name;
  }

  @override
  Widget build(BuildContext context) {
    String errorText = checkErrorText();
    if (errorText.isEmpty) {
      // nothing to import
      WidgetsBinding.instance.addPostFrameCallback((_) { onPressCancel(context); });
    }
    ValidationResult result = knowledgeField.validate();
    // a format problem shows nothing of the file, ambiguities only the field name
    bool formatProblem = result == ValidationResult.inputError;
    bool ambiguousBothDirections = result == ValidationResult.ambiguousBothDirections;
    bool ambiguousKeys = ! formatProblem && ! ambiguousBothDirections && knowledgeField.isAmbiguousInForwardDirectionOnly();
    bool showAllData = ! formatProblem && ! ambiguousBothDirections && ! ambiguousKeys;
    String title = isReversed ? textImportCheckReversedDataOf : textImportCheckDataOf;

    return Scaffold(
        appBar: AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: false),
        body: Scaffold(
            appBar: AssTraAppBar(mainTitle: '', subTitle: textManageKnowledgeTitle, subTitleSubLine: textImportSubtitle, withFlowControlIcon: true),
            body: Scrollbar(child: SingleChildScrollView(child: Column(children: [
              const SizedBox(height: 20),
              if (! formatProblem) ...[
                Text.rich(TextSpan(children: AssTraStringUtil.toMarkdownLineSpans("$title\n*${knowledgeField.importFileName}*", 22)),
                          textAlign: TextAlign.center),
                const SizedBox(height: 20),
                keyNameInput,
                const SizedBox(height: 20),
                valueNameInput,
                const SizedBox(height: 20),
              ],
              if (showAllData) ...[
                forwardQuestionInput,
                const SizedBox(height: 20),
                backwardQuestionInput,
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
                  ElevatedButton(
                      onPressed: () => onPressOk(context),
                      style: okButtonStyle,
                      child: const Text(textMainOkButtonText)
                  ),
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
    var keyExample = knowledgeField.ambiguousKeyExample!;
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
    if (knowledgeField.keyValuePairs.isEmpty) return '';
    ValidationResult result = knowledgeField.validate();
    if (result == ValidationResult.inputError) {
      return knowledgeField.keyValuePairs['Error']!;
    }
    if (result == ValidationResult.ambiguousBothDirections) {
      return ambiguityErrorText();
    }
    if (result == ValidationResult.tooFewElements) {
      return textImportTooViewAssociations;
    }
    return '-';
  }

  String ambiguityErrorText() {
    var keyExample = knowledgeField.ambiguousKeyExample!;
    var valueExample = knowledgeField.ambiguousValueExample!;
    return textImportAmbiguousBothDirections
        .replaceFirst('<KV>', keyExample.value.join("', '"))
        .replaceFirst('<K>', keyExample.key)
        .replaceFirst('<VK>', valueExample.value.join("', '"))
        .replaceFirst('<V>', valueExample.key);
  }

  // shows the reversed import data including the current inputs for checking, the import itself still needs OK
  onPressReverse(BuildContext context) {
    KnowledgeField reversed = knowledgeField.reversed(area: areaNameInput.value,
                                                      keyName: keyNameInput.value, valueName: valueNameInput.value,
                                                      questionForward: forwardQuestionInput.value, questionBackwards: backwardQuestionInput.value);
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => AssTraImportView(reversed, isReversed: true)));
  }

  // back to the app main page, which still shows the knowledge management overview
  onPressCancel(BuildContext context) {
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  onPressOk(BuildContext context) {
    KnowledgeField newKnowledgeField = KnowledgeField(areaNameInput.value,
                                                      keyNameInput.value, valueNameInput.value,
                                                      type.value,
                                                      forwardQuestionInput.value, backwardQuestionInput.value);
    knowledgeField.keyValuePairs.forEach((key, value) {newKnowledgeField.addKeyValuePair(key, value);});
    var knownField = appRuntimeData.findKnowledgeFieldLike(newKnowledgeField);
    if (knownField != null) {
      String message = textDialogNewKnowledgeFieldOverwritten.replaceFirst("<XY>", newKnowledgeField.getName());
      AssTraDialogUtil.showDecisionBox(context, textDialogOverwriteTitle, message).then((ok) {
        if (!context.mounted) return;
        if (ok) {
          appRuntimeData.deleteKnowledgeField(knownField.id);
          appRuntimeData.saveKnowledgeField(newKnowledgeField);
        }
        Navigator.push(context, MaterialPageRoute(builder: (context) => appMainPage.getDefaultPage()));
      });
    } else {
      appRuntimeData.saveKnowledgeField(newKnowledgeField);
      Navigator.push(context, MaterialPageRoute(builder: (context) => appMainPage.getDefaultPage()));
    }
  }

}
