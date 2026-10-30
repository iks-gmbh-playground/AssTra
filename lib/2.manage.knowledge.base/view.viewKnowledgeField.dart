import 'package:asstra/2.manage.knowledge.base/text.manage.knowledge.base.dart';
import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/common/widgets/asstra_app_bar.dart';
import 'package:asstra/common/widgets/string_input.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import '../1.library.train.and.play/texts/text.startdialog.dart';
import '../common/asstra.constants.dart';
import 'do.manage.knowledge.base.dart';

class AssTraViewKnowledgeFieldView extends StatefulWidget {
  final KnowledgeField knowledgeField;
  final List<String> associationsToDisplayTextFilter = List.empty(growable: true);
  final List<String> associationsToDisplay = List.empty(growable: true);
  bool isDeleteModeActive = false;
  bool isAddModeActive = false;
  bool isEditModeActive = false;
  String editedOldKey = '';
  bool isOkAllowed = false;
  String enteredKey = '';
  String enteredValue = '';
  bool forwardsButtonPressed = false;
  bool backwardsButtonPressed = false;

  AssTraViewKnowledgeFieldView(this.knowledgeField, {super.key}) {
    initAssociationsToDisplay();
  }

  void initAssociationsToDisplay() {
    for (int i = 0; i < knowledgeField.keyValuePairs.length; i++) {
      associationsToDisplay.add(knowledgeField.getAssociationAsString(i));
      associationsToDisplayTextFilter.add(knowledgeField.getAssociationAsString(i));
    }
  }

  @override
  State<AssTraViewKnowledgeFieldView> createState() => _AssTraViewKnowledgeFieldViewState();
}

class _AssTraViewKnowledgeFieldViewState extends State<AssTraViewKnowledgeFieldView>{
  _AssTraViewKnowledgeFieldViewState();

  var inputFieldKey = AsstraStringInput(name: '', initValue: '');
  var inputFieldValue = AsstraStringInput(name: '', initValue: '');

  @override
  Widget build(BuildContext context) {
    if (widget.isAddModeActive || widget.isEditModeActive) {

      inputFieldKey = AsstraStringInput(name: 'Key', initValue: widget.enteredKey, multiline: true, onChanged: (value) => {checkOkAllowed()});
      inputFieldValue = AsstraStringInput(name: 'Value', initValue: widget.enteredValue, multiline: true, onChanged: (value) => {checkOkAllowed()});
      return Scaffold(
          appBar: AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: false),
          body: Scaffold(
              appBar: AssTraAppBar(mainTitle: '', subTitle: textManageKnowledgeTitle, subTitleSubLine: textViewModifySubtitle, withFlowControlIcon: true),
              body: SingleChildScrollView(child: Column(children: [
                  const SizedBox(height: 20),
                  Center(child: AssTraStringUtil.markdownStringToSizedText22(widget.isEditModeActive ? textEditAssociation : textNewAssociation)),
                  Center(child: AssTraStringUtil.markdownStringToSizedText22('*${widget.knowledgeField.getName()}*')),
                  const SizedBox(height: 20),
                  inputFieldKey,
                  const SizedBox(height: 20),
                  inputFieldValue,
                  if (isInputInvalid()) const Padding(padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: Text(textKeyValueInvalid, style: TextStyle(color: Colors.red, fontSize: 16))),
                  const SizedBox(height: 20),
                  Row(children: [
                    const Spacer(),
                    ElevatedButton(
                        onPressed: widget.isOkAllowed ? () => onPressOk(context) : null,
                        style: okButtonStyle,
                        child: const Text(textMainOkButtonText)
                    ),
                    const Spacer(),
                    ElevatedButton(
                        onPressed: () => onPressCancel(context),
                        style: cancelButtonStyle,
                        child: const Text(textMainCancelButtonText)
                    ),
                    const Spacer()
                  ])
              ]))
          ));
    }

    bool hideResetButton = ! anythingLearned() || widget.forwardsButtonPressed || widget.backwardsButtonPressed || isTextFilterActive();
    bool showLearnNumber = widget.forwardsButtonPressed || widget.backwardsButtonPressed || isTextFilterActive();

    return Scaffold(
        appBar: AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: false),
        body: Scaffold(
            appBar: AssTraAppBar(mainTitle: '', subTitle: textManageKnowledgeTitle, subTitleSubLine: textViewModifySubtitle, withFlowControlIcon: true),
            body: Column(children: [
              const SizedBox(height: 20),
              Center(child: AssTraStringUtil.markdownStringToSizedText22('*${widget.knowledgeField.getName()}*')),
              Center(child: AssTraStringUtil.markdownStringToSizedText22('(${widget.knowledgeField.keyValuePairs.length.toString()} associations)')),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                AssTraStringUtil.markdownStringToSizedText22(textTypeLabel),
                const SizedBox(width: 10),
                ElevatedButton.icon(onPressed: onToggleType, style: neutralButtonStyle,
                    icon: Icon(widget.knowledgeField.getIcon()), label: Text(widget.knowledgeField.type)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                const SizedBox(width: 10), const Icon(searchIcon, size: 44), const SizedBox(width: 10),
                Expanded(child: AsstraStringInput(name: textKeyOrValue, initValue: '', onChanged: (value) => {applyTextFilter(value, context)})),
                const SizedBox(width: 10),
                Visibility(visible: ! widget.isDeleteModeActive, child: IconButton(icon: const Icon(addIcon, size: 44), onPressed: () => { onAddNewPressed(context) })),
                Visibility(visible: widget.isDeleteModeActive, child: IconButton(icon: const Icon(deleteIcon, size: 44), onPressed: () => { onDeletePressed(context) })),
              ],),
              const SizedBox(height: 20),
              Align(alignment: Alignment.centerLeft, child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    const SizedBox(width: 10), const Icon(collegeHatIcon, size: 44), const SizedBox(width: 15),
                    ElevatedButton(onPressed: () { applyLearnedFilter(textStartdialogForwards); },
                        style: widget.forwardsButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                        child: const Text(textStartdialogForwards)),
                    const SizedBox(width: 15),
                    ElevatedButton(onPressed: () { applyLearnedFilter(textStartdialogBackwards); },
                        style: widget.backwardsButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                        child: const Text(textStartdialogBackwards)),
                    const SizedBox(width: 15),
                    Visibility(visible:showLearnNumber, child: AssTraStringUtil.markdownStringToSizedText18(getNumberLearnedAssociationsString())),
                    Visibility(visible: ! hideResetButton, child:  ElevatedButton(onPressed: resetLearnedResults,
                               style: okButtonStyle, child: const Text(textStartdialogReset)))
                  ],))),
              const SizedBox(height: 20),
              Expanded(child: ListView.builder(
                  itemCount: widget.associationsToDisplay.length,
                  itemBuilder: (BuildContext context, int index) {
                    String association = widget.associationsToDisplay.elementAt(index);
                    return InkWell(
                        onTap: () => onEditPressed(association),
                        child: Container(
                            height: 50,
                            decoration: BoxDecoration(
                                color: const Color.fromRGBO(220, 220, 220, 100),
                                border: Border.all(
                                    color: Colors.purple,
                                    width: 1
                                )
                            ),
                            child: createListRowCenter(association)
                        ));
                  }
              )),
            ])
        ));
  }

  bool anythingLearned() {
    List<String>? forwardsLearned = appRuntimeData.associationsLearned.forwardsLearned[widget.knowledgeField.id];
    if (forwardsLearned != null && forwardsLearned.isNotEmpty) {
      return true;
    }
    List<String>? backwardsLearned = appRuntimeData.associationsLearned.backwardsLearned[widget.knowledgeField.id];
    if (backwardsLearned != null && backwardsLearned.isNotEmpty) {
      return true;
    }
    return false;
  }

  void applyLearnedFilter(String type) {
    if (type == textStartdialogForwards) {
      widget.forwardsButtonPressed = ! widget.forwardsButtonPressed;
    } else {
      widget.backwardsButtonPressed = ! widget.backwardsButtonPressed;
    }
    filterForwardsBackwards();
  }

  void filterForwardsBackwards() {
    List<String> toRemove = List.empty(growable: true);
    widget.associationsToDisplay.clear();
    for (var element in widget.associationsToDisplayTextFilter) {widget.associationsToDisplay.add(element);}
    List<String>? forwardsLearned = appRuntimeData.associationsLearned.forwardsLearned[widget.knowledgeField.id];
    List<String>? backwardsLearned = appRuntimeData.associationsLearned.backwardsLearned[widget.knowledgeField.id];

    if (widget.forwardsButtonPressed && !widget.backwardsButtonPressed) {
        filterElementsToDisplay(widget.associationsToDisplay, forwardsLearned, toRemove);
    }

    if ( ! widget.forwardsButtonPressed && widget.backwardsButtonPressed) {
      filterElementsToDisplay(widget.associationsToDisplay, backwardsLearned, toRemove);
    }

    if (widget.forwardsButtonPressed && widget.backwardsButtonPressed) {
      List<String> learned = List.empty(growable: true);
      if (forwardsLearned != null) learned.addAll(forwardsLearned);
      if (backwardsLearned != null) {
        backwardsLearned.where((element) => ! learned.contains(element))
                        .forEach((element) {learned.add(element);});
      }
      filterElementsToDisplay(widget.associationsToDisplay, learned, toRemove);
    }

    for (var element in toRemove) {widget.associationsToDisplay.remove(element);}
    setState(() {});
  }


  void filterElementsToDisplay(
      List<String> displayCandidates,
      List<String>? filterCriteria,
      List<String> toRemove)
  {
    if (filterCriteria == null) {
      for (var e in displayCandidates) {toRemove.add(e);}
    } else {
      for (var element in displayCandidates) {
        String key = keyFromAssociation(element);
        if (! filterCriteria.contains(key) && ! toRemove.contains(element)) {
          toRemove.add(element);
        }
      }
    }
  }

  String keyFromAssociation(String element) => element.split("-")[0].trim();

  void applyTextFilter(String text, BuildContext context) {
    widget.associationsToDisplay.clear();
    widget.associationsToDisplayTextFilter.clear();

    if (text.isEmpty) {
      widget.initAssociationsToDisplay();
      widget.isDeleteModeActive = false;
    } else {
      var splitResult = text.split(" - ");
      var keyMatches = widget.knowledgeField.getKeyMatches(splitResult.elementAt(0));
      var valueMatches = widget.knowledgeField.getValueMatches(splitResult.elementAt(0));
      widget.associationsToDisplay.addAll(keyMatches);
      valueMatches.where((element) => ! widget.associationsToDisplay.contains(element))
                  .forEach((element) { widget.associationsToDisplay.add(element); });
      widget.isDeleteModeActive = widget.associationsToDisplay.length == 1;

      for (var element in widget.associationsToDisplay) { widget.associationsToDisplayTextFilter.add(element);}
    }

    filterForwardsBackwards();
    setState(() {});
  }

  void onAddNewPressed(BuildContext context) {
    widget.isAddModeActive = true;
    widget.enteredKey = '';
    widget.enteredValue = '';
    setState(() {});
  }

  void onDeletePressed(BuildContext context) {
    String toDelete = widget.associationsToDisplay.elementAt(0);
    String keyOfToDelete = widget.knowledgeField.keyOfAssociation(toDelete) ?? toDelete.split(" - ").first;
    if (! KnowledgeField.hasEnoughDistinctValues(widget.knowledgeField.getNumberOfDistinctValuesAfterChange(keyOfToDelete, null))) {
      AssTraDialogUtil.showProblemBox(context, textDeleteProblemDialogTitle, textDeleteProblemDialogMessage);
      return;
    }
    AssTraDialogUtil.showDecisionBox(context, textDeleteQuestionDialogTitle, 'Association: *$toDelete*')
                    .then((ok) {
                      if (ok) {
                        widget.knowledgeField.deleteKeyValuePair(widget.associationsToDisplay.elementAt(0));
                        appRuntimeData.updateKnowledgeField(widget.knowledgeField);
                        appRuntimeData.deleteAssociationLearned(widget.knowledgeField.id, keyOfToDelete);
                        widget.associationsToDisplay.remove(toDelete);
                        setState(() {});
                      }
                    });
  }

  void onEditPressed(String association) {
    String? key = widget.knowledgeField.keyOfAssociation(association);
    if (key == null) return;
    widget.editedOldKey = key;
    widget.enteredKey = key;
    widget.enteredValue = widget.knowledgeField.keyValuePairs[key]!;
    widget.isOkAllowed = ! isInputInvalid();
    widget.isEditModeActive = true;
    setState(() {});
  }

  void onPressSaveEdit(BuildContext context) {
    String newKey = inputFieldKey.getValue();
    if (newKey != widget.editedOldKey && widget.knowledgeField.doesKeyExist(newKey)) {
      String? existingValue = widget.knowledgeField.keyValuePairs[newKey];
      AssTraDialogUtil.showDecisionBox(context, textOverwriteQuestionDialogTitle, textOverwriteQuestionDialogMessage.replaceFirst('<XY>', '$newKey - $existingValue'))
                      .then((ok) { if (ok && context.mounted) {onPressSaveEdit2(context);} });
      return;
    }
    onPressSaveEdit2(context);
  }

  void onPressSaveEdit2(BuildContext context) {
    String oldKey = widget.editedOldKey;
    String newKey = inputFieldKey.getValue();
    String newValue = inputFieldValue.getValue();
    if (! KnowledgeField.hasEnoughDistinctValues(widget.knowledgeField.getNumberOfDistinctValuesAfterReplace(oldKey, newKey, newValue))) {
      AssTraDialogUtil.showProblemBox(context, textOverwriteProblemDialogTitle, textOverwriteProblemDialogMessage);
      return;
    }
    widget.knowledgeField.replaceKeyValuePair(oldKey, newKey, newValue);
    appRuntimeData.updateKnowledgeField(widget.knowledgeField);
    if (newKey != oldKey) {
      appRuntimeData.deleteAssociationLearned(widget.knowledgeField.id, oldKey);
    }
    widget.associationsToDisplay.clear();
    widget.associationsToDisplayTextFilter.clear();
    widget.initAssociationsToDisplay();
    widget.isEditModeActive = false;
    widget.isDeleteModeActive = false; // the text filter is empty again
    setState(() {});
  }

  void onPressOk(BuildContext context) {
    if (widget.isEditModeActive) {
      onPressSaveEdit(context);
      return;
    }
    String enteredKey = inputFieldKey.getValue();
    var keyExists = widget.knowledgeField.doesKeyExist(enteredKey);
    if (keyExists) {
      String? oldValue = widget.knowledgeField.keyValuePairs[enteredKey];
      AssTraDialogUtil.showDecisionBox(context, textOverwriteQuestionDialogTitle, textOverwriteQuestionDialogMessage.replaceFirst('<XY>', '$enteredKey - $oldValue'))
                      .then((ok) { if (ok && context.mounted) {onPressAdd2(context);} });
      return;
    }
    onPressAdd2(context);
  }

  void onPressAdd2(BuildContext context) {
    String enteredKey = inputFieldKey.getValue();
    String enteredValue = inputFieldValue.getValue();
    if (widget.knowledgeField.doesKeyExist(enteredKey)
        && ! KnowledgeField.hasEnoughDistinctValues(widget.knowledgeField.getNumberOfDistinctValuesAfterChange(enteredKey, enteredValue))) {
      AssTraDialogUtil.showProblemBox(context, textOverwriteProblemDialogTitle, textOverwriteProblemDialogMessage);
      return;
    }
    widget.knowledgeField.addKeyValuePairAsFirst(inputFieldKey.value, inputFieldValue.value);
    appRuntimeData.updateKnowledgeField(widget.knowledgeField);
    widget.associationsToDisplay.clear();
    widget.initAssociationsToDisplay();
    widget.isAddModeActive = false;
    setState(() {});
  }

  void onToggleType() {
    widget.knowledgeField.type = widget.knowledgeField.type == KnowledgeFieldType.twoWay.name
        ? KnowledgeFieldType.oneWay.name : KnowledgeFieldType.twoWay.name;
    appRuntimeData.updateKnowledgeField(widget.knowledgeField);
    setState(() {});
  }

  void onPressCancel(BuildContext context) {
    inputFieldKey.value = '';
    inputFieldValue.value = '';
    widget.isAddModeActive = false;
    widget.isEditModeActive = false;
    setState(() {});
  }

  void checkOkAllowed() {
    widget.enteredKey = inputFieldKey.getValue();
    widget.enteredValue = inputFieldValue.getValue();
    widget.isOkAllowed = widget.enteredKey.isNotEmpty && widget.enteredValue.isNotEmpty && ! isInputInvalid();
    setState(() {});
  }

  /// something was entered which would not survive the export file; an empty input is just not finished yet
  bool isInputInvalid() {
    bool invalid(String text) => text.isNotEmpty && ! KnowledgeField.isValidKeyOrValue(text);
    return invalid(widget.enteredKey) || invalid(widget.enteredValue);
  }

  void resetLearnedResults() {
    bool b1 = widget.forwardsButtonPressed;
    bool b2 = widget.backwardsButtonPressed;
    widget.forwardsButtonPressed = true;
    int num = getNumberOfLearningSuccesses();
    widget.forwardsButtonPressed = false;
    widget.backwardsButtonPressed = true;
    num = num + getNumberOfLearningSuccesses();
    widget.forwardsButtonPressed = b1;
    widget.backwardsButtonPressed = b2;

    AssTraDialogUtil.showDecisionBox(context, textResetQuestionDialogTitle,
        textResetQuestionDialogText.replaceFirst("<X>", num.toString()))
        .then((ok) {
      if (ok) {
        appRuntimeData.deleteAllAssociationsLearned(widget.knowledgeField.id);
        setState(() {
        });
      }
    });


  }

  String getNumberLearnedAssociationsString() {
    if (isTextFilterActive()) {
      return "";  // no info here
    }
    return "# *${getNumberOfLearningSuccesses()}*";
  }

  int getNumberOfLearningSuccesses() {
    List<String> learned = List.empty(growable: true);
    if (widget.forwardsButtonPressed) {
      var forwardsLearned = appRuntimeData.associationsLearned.forwardsLearned[widget.knowledgeField.id];
      if (forwardsLearned != null) learned.addAll(forwardsLearned);
      if (widget.backwardsButtonPressed) {
        var backwardsLearned = appRuntimeData.associationsLearned.backwardsLearned[widget.knowledgeField.id];
        if (backwardsLearned != null) {
          backwardsLearned.where((element) => ! learned.contains(element)).forEach((element) {learned.add(element);});
        }
      }
    } else {
      if (widget.backwardsButtonPressed) {
        var backwardsLearned = appRuntimeData.associationsLearned.backwardsLearned[widget.knowledgeField.id];
        if (backwardsLearned != null) learned.addAll(backwardsLearned);
      }
    }
    return learned.length;
  }

  bool isTextFilterActive() {
    return widget.associationsToDisplayTextFilter.length != widget.knowledgeField.keyValuePairs.length;
  }

  Row createListRowCenter(String association) {
    String learnedForward = " ";
    String learnedBackward = " ";
    String key = widget.knowledgeField.keyOfAssociation(association) ?? association.split("-").elementAt(0).trim();
    String value = widget.knowledgeField.keyValuePairs[key] ?? '';
    List<String>? forwardsLearned = appRuntimeData.associationsLearned.forwardsLearned[widget.knowledgeField.id];
    if (forwardsLearned != null && forwardsLearned.contains(key)) {
      learnedForward = "F ";
    }
    List<String>? backwardsLearned = appRuntimeData.associationsLearned.backwardsLearned[widget.knowledgeField.id];
    if (backwardsLearned != null && backwardsLearned.contains(key)) {
      learnedBackward = " B";
    }

    // the hyphen stays in the middle, key and value each get one half and are abbreviated if they do not fit
    return Row(children: [
      SizedBox(width: learnedMarkerWidth, child: Text(learnedBackward)),
      Expanded(child: singleLineText(key, TextAlign.right)),
      const Text(' - ', style: standardTextStyle),
      Expanded(child: singleLineText(value, TextAlign.left)),
      SizedBox(width: learnedMarkerWidth, child: Text(learnedForward, textAlign: TextAlign.right))
    ]);
  }

  static const double learnedMarkerWidth = 24;

  Text singleLineText(String text, TextAlign textAlign) {
    return Text(text.replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' '),
        style: standardTextStyle, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: textAlign);
  }

}
