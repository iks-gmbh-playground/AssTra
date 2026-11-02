import 'dart:io';

import 'package:asstra/2.manage.knowledge.base/text.manage.knowledge.base.dart';
import 'package:asstra/2.manage.knowledge.base/view.importKnowledgeField.dart';
import 'package:asstra/2.manage.knowledge.base/view.viewKnowledgeField.dart';
import 'package:asstra/common/utils/asstra.util.io.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/common/widgets/asstra_app_bar.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/widgets/app_main_page.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import '../common/asstra.constants.dart';
import '../common/utils/asstra.util.dialog.dart';
import '../common/widgets/knowledge_field_selection.dart';
import '../common/widgets/wait_state_widget.dart';
import 'do.manage.knowledge.base.dart';


enum KnowledgeBaseManagementAction { import('Import'), export('Export'), delete('Delete'), viewModify('View / Modify');
  const KnowledgeBaseManagementAction(this.displayValue);
  final String displayValue;
  static KnowledgeBaseManagementAction fromDisplayValue(String aDisplayValue) {
    try {
      return KnowledgeBaseManagementAction.values.where((element) => element.displayValue == aDisplayValue).first;
    } catch (exception) {
    return KnowledgeBaseManagementAction.import;
    }
  }
}


/// main entry point into management of knowledge base
class AssTraManageKnowledgeView extends StatefulWidget {
  final List<KnowledgeField> libraryData;
  final TextStyle textStyle =  const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.black);

  const AssTraManageKnowledgeView( {required this.libraryData, super.key});

  @override
  State<AssTraManageKnowledgeView> createState() => _AssTraManageKnowledgeViewState();
}

class _AssTraManageKnowledgeViewState extends State<AssTraManageKnowledgeView> {
  _AssTraManageKnowledgeViewState();

  // The page widget is created once when the app starts and shown again and again: what was chosen here belongs to
  // this visit, so every visit starts with the choice of the action, the last one preselected.
  late KnowledgeBaseManagementAction selectedAction;
  KnowledgeField? selectedKnowledgeField;
  bool readyToSelectKnowledgeField = false;

  @override
  void initState() {
    super.initState();
    selectedAction = KnowledgeBaseManagementAction.fromDisplayValue(appRuntimeData.lastValueSetting.getLastKnowledgeFieldAction());
  }

  @override
  Widget build(BuildContext context) {

    if (readyToSelectKnowledgeField) {

      if (selectedAction == KnowledgeBaseManagementAction.export) {
        return Scaffold(
                appBar: AssTraAppBar(mainTitle: '', subTitle: textManageKnowledgeTitle, subTitleSubLine: textExportSubtitle,
                                     withFlowControlIcon: true, backFunction: getBackFunction()),
                body: KnowledgeFieldSelection(onSelect: (value) {onKnowledgeFieldSelected(context,value);},
                                              headline: const Text(textExportSelection, style: TextStyle(fontSize: 20.0)))
        );
      }


      if (selectedAction == KnowledgeBaseManagementAction.delete) {
        return Scaffold(
                appBar: AssTraAppBar(mainTitle: '', subTitle: textManageKnowledgeTitle, subTitleSubLine: textDeleteSubtitle,
                                     withFlowControlIcon: true, backFunction: getBackFunction()),
                body: KnowledgeFieldSelection(onSelect: (value) {onKnowledgeFieldSelected(context,value);},
                    headline: const Text(textDeleteSelection, style: TextStyle(fontSize: 20.0)))
        );
      }

      if (selectedAction == KnowledgeBaseManagementAction.viewModify) {
        return Scaffold(
                appBar: AssTraAppBar(mainTitle: '', subTitle: textManageKnowledgeTitle, subTitleSubLine: textViewModifySubtitle,
                                     withFlowControlIcon: true, backFunction: getBackFunction()),
                body: KnowledgeFieldSelection(onSelect: (value) {onKnowledgeFieldSelected(context,value);},
                    headline: const Text(textViewModifySelection, style: TextStyle(fontSize: 20.0)))
        );
      }
    }

    // default / overview / action selection
    return createActionSelectScaffold();
  }

  Widget createActionDropdown() {
    return DropdownButton<String>(
      value: selectedAction.displayValue,
      isExpanded: true,
      items: getKnowledgeFieldActionsAsDropdownItems(widget.textStyle),
      onChanged: (value) {onActionChangedPressed(context, value!);},
      dropdownColor: Theme.of(context).colorScheme.secondary,
    );
  }

  List<DropdownMenuItem<String>> getKnowledgeFieldActionsAsDropdownItems(TextStyle textStyle) {
    List<String> itemNames = KnowledgeBaseManagementAction.values.map((e) => e.displayValue).toList();
    return itemNames.map((item) => DropdownMenuItem<String>(value: item, child: Center(child:Text(item, style: textStyle)))).toList();
  }


  Widget createActionSelectScaffold() {
    return Scaffold(
        appBar: const AssTraAppBar(mainTitle: '', subTitle: textManageKnowledgeTitle, subTitleSubLine: '', withFlowControlIcon: false),
        body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                AssTraStringUtil.markdownStringToSizedText22(textOverviewDescription),
                const SizedBox(height: 40),
                Container(
                    height: 50,
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.tertiary),
                    alignment: Alignment.topCenter,
                    child: createActionDropdown()
                ),
                const SizedBox(height: 40),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: ElevatedButton(onPressed: () => onPressOk(context),
                      style: okButtonStyle,
                      child: const Text(textMainOkButtonText)
                  ),
                )
              ],
            )
        )
    );
  }

  VoidCallback getBackFunction() {
    return () {
      selectedKnowledgeField = null;
      readyToSelectKnowledgeField = false;
      setState(() {});
    };
  }

  void onActionChangedPressed(BuildContext context, Object value) {
    selectedAction = KnowledgeBaseManagementAction.fromDisplayValue(value.toString());
    setState(() {});
    appRuntimeData.lastValueSetting.setLastKnowledgeFieldAction(selectedAction.displayValue);
    AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.saveLastValueSetting(appRuntimeData.lastValueSetting));
  }

  void onKnowledgeFieldSelected(BuildContext context, KnowledgeField value) {
    selectedKnowledgeField = value;
    onPressOk(context);
  }

  void onPressOk(BuildContext context) {
    if (selectedAction == KnowledgeBaseManagementAction.import) {
      doImport(context);
    } else {
      if (readyToSelectKnowledgeField) {
        if (selectedAction == KnowledgeBaseManagementAction.export) {
          if (selectedKnowledgeField != null) doExport(context, selectedKnowledgeField);
        } else if (selectedAction == KnowledgeBaseManagementAction.delete) {
          if (selectedKnowledgeField != null) doDelete(context, selectedKnowledgeField);
        } else if (selectedAction == KnowledgeBaseManagementAction.viewModify) {
          if (selectedKnowledgeField != null) doView(context, selectedKnowledgeField);
        }
      } else {
        readyToSelectKnowledgeField = true;
      }
    }
    setState(() {});
  }

  void doImport(BuildContext context) {
    // the import view is made once, from what was read: it keeps the inputs of the user
    var future = readKnowledgeFieldFromFile().then(AssTraImportView.new);
    Navigator.push(context, MaterialPageRoute<void>(builder: (context) => WaitStateWidget(
        future: future,
        targetBuilder: (importView) => importView as AssTraImportView)));
  }

  Future<KnowledgeField> readKnowledgeFieldFromFile() async {
    try {
      File? file = await AssTraIoUtil.pickFile();
      if (file == null) return KnowledgeField.importFailed(textImportCannotAccessFile);
      try {
        // the size is checked before the content is read: a huge file must not fill the memory
        if (await file.length() > maxImportFileBytes) return KnowledgeField.importFailed(textImportFileTooLarge);
        String fileContent = await file.readAsString();
        KnowledgeField toReturn = KnowledgeField.formString(fileContent);
        toReturn.importFileName = file.uri.pathSegments.last;
        if (toReturn.isEmptyImport) toReturn.importError = textImportTooViewAssociations;
        return toReturn;
      } finally {
        await AssTraIoUtil.clearPickedFiles(file);
      }
    } catch (exception) {
      return KnowledgeField.importFailed(textImportFormatProblem);
    }
  }

  void doExport(BuildContext context, KnowledgeField? knowledgeField) {
    var filename = 'AssTra_${knowledgeField?.getName().replaceFirst(' - ', '_')}.txt';
    var future = AssTraIoUtil.saveFile(filename, knowledgeField.toString());
    Navigator.push(context, MaterialPageRoute<void>(builder: (context) => WaitStateWidget(
        future: future,
        targetBuilder: (_) => const Scaffold())));
    future.then((savedAs) {
      if (! context.mounted) return;
      appMainPage.goToDefaultPage(context);
      // savedAs == "": cancelled in the file dialog or saving failed, nothing was exported
      if (savedAs == "") return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        var mainContext = appMainPage.mainContext;
        if (mainContext != null && mainContext.mounted) {
          AssTraDialogUtil.showInfoBox(mainContext, textExportOkDialogTitle, textExportOkDialogMessage.replaceFirst('<XY>', filename));
        }
      });
    });
  }

  void doDelete(BuildContext context, KnowledgeField? knowledgeField) {
    AssTraDialogUtil.showDecisionBox(context, textDeleteQuestionDialogTitle, 'Knowledge Field *${knowledgeField?.getName()}*').then((ok) async {
      if (!context.mounted || !ok) return;
      var name = knowledgeField!.getName();
      // the main page is shown when everything is deleted, a failure is shown here
      if (! await AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.deleteKnowledgeField(knowledgeField.id))) return;
      if (!context.mounted) return;
      appMainPage.goToDefaultPage(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        var mainContext = appMainPage.mainContext;
        if (mainContext != null && mainContext.mounted) AssTraDialogUtil.showInfoBox(mainContext, "Note", "Knowledge field *$name* has been deleted.");
      });
    });
  }

  void doView(BuildContext context, KnowledgeField? knowledgeField) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (context) => AssTraViewKnowledgeFieldView(knowledgeField!)));
  }

}
