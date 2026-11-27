import 'dart:io';

import 'package:asstra/2.manage.knowledge.base/text.manage.knowledge.base.dart';
import 'package:asstra/2.manage.knowledge.base/view.importKnowledgeField.dart';
import 'package:asstra/2.manage.knowledge.base/view.viewKnowledgeField.dart';
import 'package:asstra/common/utils/asstra.util.io.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/common/widgets/asstra_app_bar.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/widgets/app_main_page.dart';
import 'package:flutter/material.dart';

import '../common/asstra.constants.dart';
import '../common/utils/asstra.util.dialog.dart';
import '../common/widgets/knowledge_field_selection.dart';
import '../common/widgets/wait_state_widget.dart';
import 'do.manage.knowledge.base.dart';


enum KnowledgeBaseManagementAction {
  import('Import', Colors.purple),
  export('Export', Colors.blue),
  delete('Delete', Colors.orange),
  viewModify('View / Modify', Colors.green);
  const KnowledgeBaseManagementAction(this.displayValue, this.buttonColor);
  final String displayValue;
  /// background of the button in the overview, the text is white
  final MaterialColor buttonColor;
}


/// main entry point into management of knowledge base
class AssTraManageKnowledgeView extends StatefulWidget {
  const AssTraManageKnowledgeView({super.key});

  @override
  State<AssTraManageKnowledgeView> createState() => _AssTraManageKnowledgeViewState();
}

class _AssTraManageKnowledgeViewState extends State<AssTraManageKnowledgeView> {
  _AssTraManageKnowledgeViewState();

  // The page widget is created once when the app starts and shown again and again: what was chosen here belongs to
  // this visit, so every visit starts with the four actions again.
  KnowledgeBaseManagementAction selectedAction = KnowledgeBaseManagementAction.import;
  KnowledgeField? selectedKnowledgeField;
  bool readyToSelectKnowledgeField = false;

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

  Widget createActionButton(KnowledgeBaseManagementAction action) {
    return SizedBox(
        width: double.infinity,
        height: 60,
        child: ElevatedButton(onPressed: () => onActionPressed(context, action),
            style: ElevatedButton.styleFrom(foregroundColor: Colors.white,
                backgroundColor: action.buttonColor.shade700,
                textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
            child: Text(action.displayValue)
        )
    );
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
                for (var action in KnowledgeBaseManagementAction.values) ...[
                  createActionButton(action),
                  const SizedBox(height: 36),
                ],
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

  void onActionPressed(BuildContext context, KnowledgeBaseManagementAction action) {
    selectedAction = action;
    onPressOk(context);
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
