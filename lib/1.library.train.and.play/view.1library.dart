import 'package:asstra/1.library.train.and.play/texts/text.library.dart';
import 'package:asstra/1.library.train.and.play/view.2startdialog.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/common/widgets/knowledge_field_selection.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import '../2.manage.knowledge.base/do.manage.knowledge.base.dart';
import '../common/widgets/asstra_app_bar.dart';
import '../common/widgets/string_input.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/do.main.dart';

enum LibraryListMode {area, field, fieldsOfArea}
/// what happens when a knowledge area is chosen in the area overview
enum AreaSelectionMode {goToFieldList, chooseAsWhole}

/// What the user chose on the library page. It belongs to the page list of the app, so the page shows the same choices when
/// it is built again (the list mode is remembered by the app from the start on).
class LibraryChoices {
  LibraryListMode libraryListMode = LibraryListMode.area;
  AreaSelectionMode areaSelectionMode = AreaSelectionMode.goToFieldList;
  String selectedKnowledgeArea = '';
  SortMode knowledgeAreaSortMode = SortMode.standard;
  /// what was typed into the search field of the area overview
  String knowledgeAreaSearchText = '';

  /// only the area and the field list are remembered: the fields of an area need a selected area
  LibraryChoices.fromSettings(AppLastValueSetting lastValueSetting) {
    if (lastValueSetting.getLastLibraryFilterMode() == LibraryListMode.field.name) libraryListMode = LibraryListMode.field;
  }

  LibraryChoices();
}

/// introducing view for "train and play"
class AssTraLibrary extends StatefulWidget {
  // owned by the page list of the app, so the choices survive the page being built again
  final LibraryChoices choices;

  const AssTraLibrary({required this.choices, super.key});

  /// the knowledge areas, headed by the virtual area "Recent Errors" if there are enough of them
  static List<String> getAreasToDisplay() {
    List<String> toReturn = List.empty(growable: true);
    if (appRuntimeData.getRecentErrorsTotal() > recentErrorsThreshold) toReturn.add(textLibraryRecentErrorsArea);
    toReturn.addAll(appRuntimeData.getKnowledgeAreas());
    return toReturn;
  }

  static bool isRecentErrorsArea(String knowledgeArea) => knowledgeArea == textLibraryRecentErrorsArea;

  @override
  State<AssTraLibrary> createState() => _AssTraLibraryState();
}

class _AssTraLibraryState extends State<AssTraLibrary> {
  LibraryChoices get choices => widget.choices;

  _AssTraLibraryState();

  @override
  Widget build(BuildContext context) {
    checkSelectedKnowledgeArea();
    Widget body;
    if (choices.libraryListMode == LibraryListMode.area) {
      body = createKnowledgeAreaSelection(getAreasMatchingSearchAndSort());
    } else if (choices.libraryListMode == LibraryListMode.fieldsOfArea) {
      body = createFieldsOfAreaSelection();
    } else {
      body = KnowledgeFieldSelection(onSelect: onTabKnowledgeField,
                                     headline: const Text(''),
                                     headRow: getListModeRow());
    }

    // an area can only be played as a whole, training needs a single knowledge field
    String subTitle = textMainPageTitleSub;
    if (choices.libraryListMode == LibraryListMode.area && choices.areaSelectionMode == AreaSelectionMode.chooseAsWhole) subTitle = textMainPageTitleSub2;
    return Scaffold(
        appBar: AssTraAppBar(mainTitle: '', subTitle: textMainPageTitle, subTitleSubLine: subTitle, withFlowControlIcon: false),
        body: body
    );
  }

  Row getListModeRow() {
    String text = '*$textLibraryListKnowledgeArea*';
    if (choices.libraryListMode == LibraryListMode.field) text = '*$textLibraryListKnowledgeField*';
    if (choices.libraryListMode == LibraryListMode.fieldsOfArea) text = textLibraryListKnowledgeFieldOfArea;
    return Row(children: [
      const SizedBox(width: 5),
      Expanded(child: AssTraStringUtil.markdownStringToSizedText20(text)),
      Center(child: IconButton(onPressed: onListModeChange, icon: getViewModeIcon(), padding: EdgeInsets.zero, constraints: const BoxConstraints()))
    ]);
  }

  /// two toggle buttons, the highlighted one tells what a tap on a knowledge area means
  Widget createAreaSelectionModeRow() {
    return Row(children: [
      const SizedBox(width: 5),
      Expanded(child: createAreaSelectionModeButton(AreaSelectionMode.goToFieldList, textLibraryAreaGoToFieldList)),
      const SizedBox(width: 10),
      Expanded(child: createAreaSelectionModeButton(AreaSelectionMode.chooseAsWhole, textLibraryAreaChooseAsWhole)),
      const SizedBox(width: 5)
    ]);
  }

  Widget createAreaSelectionModeButton(AreaSelectionMode mode, String text) {
    return ElevatedButton(
        onPressed: () { onAreaSelectionModeChange(mode); },
        style: choices.areaSelectionMode == mode ? pressedButtonStyle : neutralButtonStyle,
        child: Text(text, textAlign: TextAlign.center)
    );
  }

  void onAreaSelectionModeChange(AreaSelectionMode mode) {
    setState(() => choices.areaSelectionMode = mode);
  }


  void onTabKnowledgeField(KnowledgeField knowledgeField, {bool recentErrorsMode = false}) {
    List<KnowledgeField> fields = [knowledgeField];
    if (recentErrorsMode) fields = [appRuntimeData.createRecentErrorsField(knowledgeField.id)];
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (context) => AssTraStartDialog(knowledgeFields: fields, recentErrorsMode: recentErrorsMode)),
    );
  }

  void onTabKnowledgeArea(String knowledgeArea) {
    if (choices.areaSelectionMode == AreaSelectionMode.goToFieldList) {
      setState(() {
        choices.selectedKnowledgeArea = knowledgeArea;
        choices.libraryListMode = LibraryListMode.fieldsOfArea;
      });
      return;
    }

    bool recentErrorsMode = AssTraLibrary.isRecentErrorsArea(knowledgeArea);
    List<KnowledgeField> fields;
    if (recentErrorsMode) {
      // as a whole, all knowledge fields with recent errors take part
      fields = appRuntimeData.getFieldIdsWithRecentErrors(0).map((id) => appRuntimeData.createRecentErrorsField(id)).toList();
    } else {
      fields = appRuntimeData.getKnowledgeFieldIds(knowledgeArea).map((id) => appRuntimeData.getKnowledgeField(id)).toList();
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (context) => AssTraStartDialog(knowledgeFields: fields, recentErrorsMode: recentErrorsMode)),
    );
  }


  Widget createFieldsOfAreaSelection() {
    Widget fieldSelection;
    bool recentErrorsArea = AssTraLibrary.isRecentErrorsArea(choices.selectedKnowledgeArea);
    if (recentErrorsArea) {
      // only the knowledge fields with enough recent errors, the number shown is the number of recent errors
      fieldSelection = KnowledgeFieldSelection(onSelect: (KnowledgeField knowledgeField) { onTabKnowledgeField(knowledgeField, recentErrorsMode: true); },
                                               headline: const Text(''),
                                               selectableIds: () => appRuntimeData.getFieldIdsWithRecentErrors(recentErrorsThreshold),
                                               displayedCount: (id) => appRuntimeData.getRecentErrors(id).length);
    } else {
      fieldSelection = KnowledgeFieldSelection(onSelect: onTabKnowledgeField,
                                               headline: const Text(''),
                                               knowledgeArea: choices.selectedKnowledgeArea);
    }

    return Column(children: <Widget>[
      const SizedBox(height: 5),
      getListModeRow(),
      Row(children: [
        const SizedBox(width: 5),
        Expanded(child: Text.rich(TextSpan(style: const TextStyle(fontSize: 20), children: [
          const TextSpan(text: '"'),
          TextSpan(text: choices.selectedKnowledgeArea, style: const TextStyle(fontWeight: FontWeight.bold)),
          const TextSpan(text: '":')
        ])))
      ]),
      const SizedBox(height: 20),
      Expanded(child: fieldSelection),
      if (recentErrorsArea) ...[
        const SizedBox(height: 10),
        ElevatedButton(
            onPressed: onPressRemoveAllRecentErrors,
            style: cancelButtonStyle,
            child: const Text(textLibraryRemoveAllErrorsButton)),
        const SizedBox(height: 10)
      ]
    ]);
  }

  Future<void> onPressRemoveAllRecentErrors() async {
    bool confirmed = await AssTraDialogUtil.showDecisionBox(context, textLibraryRemoveAllErrorsTitle, textLibraryRemoveAllErrorsQuestion);
    if (! confirmed) return;
    if (! mounted) return;
    await AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.removeRecentErrors(appRuntimeData.getFieldIdsWithRecentErrors(0)));
    // build() leaves the "Recent Errors" view as soon as the area is gone
    if (mounted) setState(() {});
  }

  /// [areas]: the knowledge areas shown, see [getAreasMatchingSearchAndSort]
  Widget createKnowledgeAreaSelection(List<String> areas) {
    bool showSearchField = isSearchFieldShown();

    return Column(children: <Widget>[
      const SizedBox(height: 5),
      getListModeRow(),
      const SizedBox(height: 5),
      createAreaSelectionModeRow(),
      const SizedBox(height: 5),
      Visibility(visible: showSearchField, child: const SizedBox(height: 10)),
      Visibility(visible: showSearchField, child: Row(children: [
        const SizedBox(width: 5),
        const Icon(searchIcon, size: 44),
        const SizedBox(width: 5),
        Expanded(child: AsstraStringInput(name: textKeyOrValue, initValue: choices.knowledgeAreaSearchText, onChanged: (value) => {applySearchFilter(value)})),
        Center(child: IconButton(onPressed: onSort, icon: getSortModeIcon()))
      ])),
      Visibility(visible: showSearchField, child: const SizedBox(height: 10)),

      Expanded(child: Align(
          alignment: Alignment.topCenter,
          child: ListView.builder(
              itemCount: areas.length,
              itemBuilder: (BuildContext context, int index) {
                return Container(
                    height: 80,
                    decoration: BoxDecoration(
                        color: const Color.fromRGBO(220, 220, 220, 1),
                        border: Border.all(
                            color: Colors.purple,
                            width: 1
                        )
                    ),
                    child: InkWell(
                        onTap: () {
                         onTabKnowledgeArea(areas.elementAt(index));
                        },
                        splashColor: const Color.fromRGBO(0, 255, 0, 1),
                        radius: 25,
                        child: Column(
                          mainAxisSize: MainAxisSize.max,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Center(
                                child: Text(getListDisplayTextForArea(areas[index]),
                                            overflow: TextOverflow.ellipsis,
                                            style: standardTextStyle)),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Text(getFieldsInAreaAsString(areas[index]),
                                            overflow: TextOverflow.ellipsis,
                                            style: smallTextStyle))
                            ],
                        )
                    )
                );
              }
          )
      ))]);
  }

  bool isSearchFieldShown() {
    return appRuntimeData.getKnowledgeAreas().length > appRuntimeData.appConfigData.getMinListSizeToShowSearchField();
  }

  /// the list is built again with every build, so the search text is kept and applied there
  void applySearchFilter(String value) {
    setState(() => choices.knowledgeAreaSearchText = value);
  }

  /// the areas found by the search text (upper and lower case letters are equal), in the chosen order:
  /// the virtual area "Recent Errors" stays on top
  List<String> getAreasMatchingSearchAndSort() {
    var areas = AssTraLibrary.getAreasToDisplay();
    var searchText = choices.knowledgeAreaSearchText.trim().toLowerCase();
    // a search text which cannot be seen or changed anymore (too few areas left) does not filter
    if (searchText.isNotEmpty && isSearchFieldShown()) {
      areas = areas.where((area) => area.toLowerCase().contains(searchText)).toList();
    }

    var recentErrorsAreas = areas.where(AssTraLibrary.isRecentErrorsArea).toList();
    var otherAreas = areas.where((area) => ! AssTraLibrary.isRecentErrorsArea(area)).toList();
    if (choices.knowledgeAreaSortMode == SortMode.abc) {
      otherAreas.sort(compareAreaNames);
    } else if (choices.knowledgeAreaSortMode == SortMode.zxy) {
      otherAreas.sort((a, b) => compareAreaNames(b, a));
    }
    return [...recentErrorsAreas, ...otherAreas];
  }

  /// alphabetical, areas which differ in their upper and lower case letters only keep a fixed order
  int compareAreaNames(String a, String b) {
    int result = AssTraStringUtil.abcCompare(a, b);
    return result != 0 ? result : a.compareTo(b);
  }

  Icon getSortModeIcon() {
    if (choices.knowledgeAreaSortMode == SortMode.abc) return const Icon(abcSortIcon, size: 44);
    if (choices.knowledgeAreaSortMode == SortMode.zxy) return const Icon(zxySortIcon, size: 44);
    return const Icon(standardSortIcon, size: 44);
  }

  void onSort() {
    setState(() {
      if (choices.knowledgeAreaSortMode == SortMode.abc) {
        choices.knowledgeAreaSortMode = SortMode.zxy;
      } else if (choices.knowledgeAreaSortMode == SortMode.zxy) {
        choices.knowledgeAreaSortMode = SortMode.standard;
      } else {
        choices.knowledgeAreaSortMode = SortMode.abc;
      }
    });
  }

  Icon getViewModeIcon() {
    if (choices.libraryListMode == LibraryListMode.area) return const Icon(libraryFilterAreaIcon, size: 44);
    if (choices.libraryListMode == LibraryListMode.fieldsOfArea) return const Icon(libraryFilterFieldsOfAreaIcon, size: 44);
    return const Icon(libraryFilterFieldIcon, size: 44);
  }

  void onListModeChange() {
    setState(() {
      if (choices.libraryListMode == LibraryListMode.area) {
        choices.libraryListMode = LibraryListMode.field;
      } else {
        // from the field list as well as from the fields of an area back to the area overview
        choices.libraryListMode = LibraryListMode.area;
      }
    });
    appRuntimeData.lastValueSetting.setLastLibraryFilterMode(choices.libraryListMode.name);
    AssTraDialogUtil.saveOrShowProblem(context, () => appRuntimeData.saveLastValueSetting(appRuntimeData.lastValueSetting));
  }

  String getFieldsInAreaAsString(String knowledgeArea) {
    var fields = getFieldIdsInArea(knowledgeArea).map(appRuntimeData.getKnowledgeField).toList();
    fields.sort((a, b) => AssTraStringUtil.abcCompare(a.getName(), b.getName()));
    var recentErrorsArea = AssTraLibrary.isRecentErrorsArea(knowledgeArea);
    var texts = fields.map((field) => recentErrorsArea ? "${field.getName()} (${appRuntimeData.getRecentErrors(field.id).length})"
                                                       : field.getName()).toList();
    return AssTraStringUtil.listToString(texts, "  |  ");
  }

  String getListDisplayTextForArea(String knowledgeArea) {
    return "$knowledgeArea (${getFieldIdsInArea(knowledgeArea).length})";
  }

  /// the ids of the knowledge fields of the area, the virtual area "Recent Errors" contains all knowledge fields with recent errors
  List<String> getFieldIdsInArea(String knowledgeArea) {
    if (AssTraLibrary.isRecentErrorsArea(knowledgeArea)) return appRuntimeData.getFieldIdsWithRecentErrors(0);
    return appRuntimeData.getKnowledgeFieldIds(knowledgeArea);
  }

  /// the area of the "fields of area" view is gone when its last knowledge field has been deleted meanwhile
  /// (or, for "Recent Errors", when no knowledge field has enough recent errors anymore)
  void checkSelectedKnowledgeArea() {
    if (choices.libraryListMode != LibraryListMode.fieldsOfArea) return;
    bool areaGone;
    if (AssTraLibrary.isRecentErrorsArea(choices.selectedKnowledgeArea)) {
      areaGone = appRuntimeData.getFieldIdsWithRecentErrors(recentErrorsThreshold).isEmpty;
    } else {
      areaGone = ! appRuntimeData.getKnowledgeAreas().contains(choices.selectedKnowledgeArea);
    }
    if (areaGone) choices.libraryListMode = LibraryListMode.area;
  }

}
