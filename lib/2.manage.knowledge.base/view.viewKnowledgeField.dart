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

  const AssTraViewKnowledgeFieldView(this.knowledgeField, {super.key});

  @override
  State<AssTraViewKnowledgeFieldView> createState() => _AssTraViewKnowledgeFieldViewState();
}

class _AssTraViewKnowledgeFieldViewState extends State<AssTraViewKnowledgeFieldView>{
  // what the user does with the associations of this page: the page keeps it, the knowledge field keeps the associations
  final List<String> keysToDisplayTextFilter = List.empty(growable: true);
  final List<String> keysToDisplay = List.empty(growable: true);
  bool isDeleteModeActive = false;
  bool isAddModeActive = false;
  bool isEditModeActive = false;
  String editedOldKey = '';
  bool isOkAllowed = false;
  String enteredKey = '';
  String enteredValue = '';
  bool forwardsButtonPressed = false;
  bool backwardsButtonPressed = false;

  _AssTraViewKnowledgeFieldViewState();

  @override
  void initState() {
    super.initState();
    initKeysToDisplay();
  }

  /// all associations, no text filter: the lists hold keys, which identify an association (the displayed text does not)
  void initKeysToDisplay() {
    keysToDisplay.clear();
    keysToDisplayTextFilter.clear();
    keysToDisplay.addAll(widget.knowledgeField.keyValuePairs.keys);
    keysToDisplayTextFilter.addAll(widget.knowledgeField.keyValuePairs.keys);
  }

  @override
  Widget build(BuildContext context) {
    if (isAddModeActive || isEditModeActive) {

      final inputFieldKey = AsstraStringInput(name: 'Key', initValue: enteredKey, multiline: true, onChanged: (value) => checkOkAllowed(key: value));
      final inputFieldValue = AsstraStringInput(name: 'Value', initValue: enteredValue, multiline: true, onChanged: (value) => checkOkAllowed(value: value));
      return Scaffold(
          appBar: const AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: false),
          body: Scaffold(
              appBar: const AssTraAppBar(mainTitle: '', subTitle: textManageKnowledgeTitle, subTitleSubLine: textViewModifySubtitle, withFlowControlIcon: true),
              body: SingleChildScrollView(child: Column(children: [
                  const SizedBox(height: 20),
                  Center(child: AssTraStringUtil.markdownStringToSizedText22(isEditModeActive ? textEditAssociation : textNewAssociation)),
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
                        onPressed: isOkAllowed ? () => onPressOk(context) : null,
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

    bool hideResetButton = ! anythingLearned() || forwardsButtonPressed || backwardsButtonPressed || isTextFilterActive();
    bool showLearnNumber = forwardsButtonPressed || backwardsButtonPressed || isTextFilterActive();

    return Scaffold(
        appBar: const AssTraAppBar(mainTitle: textMainAppTitle, subTitle: '', subTitleSubLine: '', withFlowControlIcon: false),
        body: Scaffold(
            appBar: const AssTraAppBar(mainTitle: '', subTitle: textManageKnowledgeTitle, subTitleSubLine: textViewModifySubtitle, withFlowControlIcon: true),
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
                Visibility(visible: ! isDeleteModeActive, child: IconButton(icon: const Icon(addIcon, size: 44), onPressed: () => { onAddNewPressed(context) })),
                Visibility(visible: isDeleteModeActive, child: IconButton(icon: const Icon(deleteIcon, size: 44), onPressed: () => { onDeletePressed(context) })),
              ],),
              const SizedBox(height: 20),
              Align(alignment: Alignment.centerLeft, child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    const SizedBox(width: 10), const Icon(collegeHatIcon, size: 44), const SizedBox(width: 15),
                    ElevatedButton(onPressed: () { applyLearnedFilter(textStartdialogForwards); },
                        style: forwardsButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                        child: const Text(textStartdialogForwards)),
                    const SizedBox(width: 15),
                    ElevatedButton(onPressed: () { applyLearnedFilter(textStartdialogBackwards); },
                        style: backwardsButtonPressed ? pressedButtonStyle : neutralButtonStyle,
                        child: const Text(textStartdialogBackwards)),
                    const SizedBox(width: 15),
                    Visibility(visible:showLearnNumber, child: AssTraStringUtil.markdownStringToSizedText18(getNumberLearnedAssociationsString())),
                    Visibility(visible: ! hideResetButton, child:  ElevatedButton(onPressed: resetLearnedResults,
                               style: okButtonStyle, child: const Text(textStartdialogReset)))
                  ],))),
              const SizedBox(height: 20),
              Expanded(child: ListView.builder(
                  itemCount: keysToDisplay.length,
                  itemBuilder: (BuildContext context, int index) {
                    String key = keysToDisplay.elementAt(index);
                    return InkWell(
                        onTap: () => onEditPressed(key),
                        child: Container(
                            height: 50,
                            decoration: BoxDecoration(
                                color: const Color.fromRGBO(220, 220, 220, 1),
                                border: Border.all(
                                    color: Colors.purple,
                                    width: 1
                                )
                            ),
                            child: createListRowCenter(key)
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
      forwardsButtonPressed = ! forwardsButtonPressed;
    } else {
      backwardsButtonPressed = ! backwardsButtonPressed;
    }
    filterForwardsBackwards();
  }

  void filterForwardsBackwards() {
    List<String> toRemove = List.empty(growable: true);
    keysToDisplay.clear();
    for (var element in keysToDisplayTextFilter) {keysToDisplay.add(element);}
    List<String>? forwardsLearned = appRuntimeData.associationsLearned.forwardsLearned[widget.knowledgeField.id];
    List<String>? backwardsLearned = appRuntimeData.associationsLearned.backwardsLearned[widget.knowledgeField.id];

    if (forwardsButtonPressed && !backwardsButtonPressed) {
        filterElementsToDisplay(keysToDisplay, forwardsLearned, toRemove);
    }

    if ( ! forwardsButtonPressed && backwardsButtonPressed) {
      filterElementsToDisplay(keysToDisplay, backwardsLearned, toRemove);
    }

    if (forwardsButtonPressed && backwardsButtonPressed) {
      List<String> learned = List.empty(growable: true);
      if (forwardsLearned != null) learned.addAll(forwardsLearned);
      if (backwardsLearned != null) {
        backwardsLearned.where((element) => ! learned.contains(element))
                        .forEach((element) {learned.add(element);});
      }
      filterElementsToDisplay(keysToDisplay, learned, toRemove);
    }

    for (var element in toRemove) {keysToDisplay.remove(element);}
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
      for (var key in displayCandidates) {
        if (! filterCriteria.contains(key) && ! toRemove.contains(key)) {
          toRemove.add(key);
        }
      }
    }
  }

  void applyTextFilter(String text, BuildContext context) {
    if (text.isEmpty) {
      initKeysToDisplay();
      isDeleteModeActive = false;
    } else {
      keysToDisplay.clear();
      keysToDisplayTextFilter.clear();
      var splitResult = text.split(" - ");
      var keyMatches = widget.knowledgeField.getKeyMatches(splitResult.elementAt(0));
      var valueMatches = widget.knowledgeField.getValueMatches(splitResult.elementAt(0));
      keysToDisplay.addAll(keyMatches);
      valueMatches.where((element) => ! keysToDisplay.contains(element))
                  .forEach(keysToDisplay.add);
      isDeleteModeActive = keysToDisplay.length == 1;

      for (var element in keysToDisplay) { keysToDisplayTextFilter.add(element);}
    }

    filterForwardsBackwards();
    setState(() {});
  }

  void onAddNewPressed(BuildContext context) {
    isAddModeActive = true;
    enteredKey = '';
    enteredValue = '';
    setState(() {});
  }

  Future<void> onDeletePressed(BuildContext context) async {
    if (keysToDisplay.isEmpty) return;
    String keyOfToDelete = keysToDisplay.first;
    if (! KnowledgeField.hasEnoughDistinctValues(widget.knowledgeField.getNumberOfDistinctValuesAfterChange(keyOfToDelete, null))) {
      AssTraDialogUtil.showProblemBox(context, textDeleteProblemDialogTitle, textDeleteProblemDialogMessage);
      return;
    }
    bool ok = await AssTraDialogUtil.showDecisionBox(context, textDeleteQuestionDialogTitle,
                                                     'Association: *${widget.knowledgeField.associationAsString(keyOfToDelete)}*');
    if (! ok || ! context.mounted) return;
    var before = Map.of(widget.knowledgeField.keyValuePairs);
    widget.knowledgeField.deleteKeyValuePair(keyOfToDelete);
    keysToDisplay.remove(keyOfToDelete);
    keysToDisplayTextFilter.remove(keyOfToDelete);
    isDeleteModeActive = false; // nothing or no single association is displayed anymore
    setState(() {});
    // the learned state and the recent errors in the memory change at once
    await AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.saveKnowledgeFieldAfterChange(widget.knowledgeField, before));
  }

  void onEditPressed(String key) {
    editedOldKey = key;
    enteredKey = key;
    enteredValue = widget.knowledgeField.keyValuePairs[key] ?? '';
    isOkAllowed = ! isInputInvalid();
    isEditModeActive = true;
    setState(() {});
  }

  Future<void> onPressSaveEdit(BuildContext context) async {
    String newKey = enteredKey.trim();
    if (newKey != editedOldKey && widget.knowledgeField.doesKeyExist(newKey)) {
      String? existingValue = widget.knowledgeField.keyValuePairs[newKey];
      bool ok = await AssTraDialogUtil.showDecisionBox(context, textOverwriteQuestionDialogTitle, textOverwriteQuestionDialogMessage.replaceFirst('<XY>', '$newKey - $existingValue'));
      if (! ok || ! context.mounted) return;
    }
    await onPressSaveEdit2(context);
  }

  Future<void> onPressSaveEdit2(BuildContext context) async {
    String oldKey = editedOldKey;
    String newKey = enteredKey.trim();
    String newValue = enteredValue.trim();
    if (! KnowledgeField.hasEnoughDistinctValues(widget.knowledgeField.getNumberOfDistinctValuesAfterReplace(oldKey, newKey, newValue))) {
      AssTraDialogUtil.showProblemBox(context, textOverwriteProblemDialogTitle, textOverwriteProblemDialogMessage);
      return;
    }
    var before = Map.of(widget.knowledgeField.keyValuePairs);
    widget.knowledgeField.replaceKeyValuePair(oldKey, newKey, newValue);
    initKeysToDisplay();
    isEditModeActive = false;
    isDeleteModeActive = false; // the text filter is empty again
    setState(() {});
    await AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.saveKnowledgeFieldAfterChange(widget.knowledgeField, before));
  }

  Future<void> onPressOk(BuildContext context) async {
    if (isEditModeActive) {
      await onPressSaveEdit(context);
      return;
    }
    String typedKey = enteredKey.trim();
    if (widget.knowledgeField.doesKeyExist(typedKey)) {
      String? oldValue = widget.knowledgeField.keyValuePairs[typedKey];
      bool ok = await AssTraDialogUtil.showDecisionBox(context, textOverwriteQuestionDialogTitle, textOverwriteQuestionDialogMessage.replaceFirst('<XY>', '$typedKey - $oldValue'));
      if (! ok || ! context.mounted) return;
    }
    await onPressAdd2(context);
  }

  Future<void> onPressAdd2(BuildContext context) async {
    String typedKey = enteredKey.trim();
    String typedValue = enteredValue.trim();
    if (widget.knowledgeField.doesKeyExist(typedKey)
        && ! KnowledgeField.hasEnoughDistinctValues(widget.knowledgeField.getNumberOfDistinctValuesAfterChange(typedKey, typedValue))) {
      AssTraDialogUtil.showProblemBox(context, textOverwriteProblemDialogTitle, textOverwriteProblemDialogMessage);
      return;
    }
    var before = Map.of(widget.knowledgeField.keyValuePairs);
    widget.knowledgeField.addKeyValuePairAsFirst(typedKey, typedValue);
    initKeysToDisplay();
    isAddModeActive = false;
    setState(() {});
    await AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.saveKnowledgeFieldAfterChange(widget.knowledgeField, before));
  }

  Future<void> onToggleType() async {
    widget.knowledgeField.type = widget.knowledgeField.type == KnowledgeFieldType.twoWay.name
        ? KnowledgeFieldType.oneWay.name : KnowledgeFieldType.twoWay.name;
    setState(() {});
    await AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.updateKnowledgeField(widget.knowledgeField));
  }

  void onPressCancel(BuildContext context) {
    isAddModeActive = false;
    isEditModeActive = false;
    setState(() {});
  }

  /// the inputs report every change: the values entered are kept by the widget for the OK button
  void checkOkAllowed({String? key, String? value}) {
    enteredKey = key ?? enteredKey;
    enteredValue = value ?? enteredValue;
    isOkAllowed = enteredKey.isNotEmpty && enteredValue.isNotEmpty && ! isInputInvalid();
    setState(() {});
  }

  /// something was entered which would not survive the export file; an empty input is just not finished yet
  bool isInputInvalid() {
    bool invalid(String text) => text.isNotEmpty && ! KnowledgeField.isValidKeyOrValue(text);
    return invalid(enteredKey) || invalid(enteredValue);
  }

  void resetLearnedResults() {
    bool b1 = forwardsButtonPressed;
    bool b2 = backwardsButtonPressed;
    forwardsButtonPressed = true;
    int num = getNumberOfLearningSuccesses();
    forwardsButtonPressed = false;
    backwardsButtonPressed = true;
    num = num + getNumberOfLearningSuccesses();
    forwardsButtonPressed = b1;
    backwardsButtonPressed = b2;

    AssTraDialogUtil.showDecisionBox(context, textResetQuestionDialogTitle,
        textResetQuestionDialogText.replaceFirst("<X>", num.toString()))
        .then((ok) async {
      if (! ok || ! mounted) return;
      var saving = appRuntimeData.deleteAllAssociationsLearned(widget.knowledgeField.id); // the memory is cleared at once
      setState(() {});
      await AssTraDialogUtil.saveOrShowProblem(context, () => saving);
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
    if (forwardsButtonPressed) {
      var forwardsLearned = appRuntimeData.associationsLearned.forwardsLearned[widget.knowledgeField.id];
      if (forwardsLearned != null) learned.addAll(forwardsLearned);
      if (backwardsButtonPressed) {
        var backwardsLearned = appRuntimeData.associationsLearned.backwardsLearned[widget.knowledgeField.id];
        if (backwardsLearned != null) {
          backwardsLearned.where((element) => ! learned.contains(element)).forEach((element) {learned.add(element);});
        }
      }
    } else {
      if (backwardsButtonPressed) {
        var backwardsLearned = appRuntimeData.associationsLearned.backwardsLearned[widget.knowledgeField.id];
        if (backwardsLearned != null) learned.addAll(backwardsLearned);
      }
    }
    return learned.length;
  }

  bool isTextFilterActive() {
    return keysToDisplayTextFilter.length != widget.knowledgeField.keyValuePairs.length;
  }

  Row createListRowCenter(String key) {
    String learnedForward = " ";
    String learnedBackward = " ";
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
