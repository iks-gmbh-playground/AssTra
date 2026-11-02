import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/app.runtime.dart';
import 'package:flutter/material.dart';


import '../../text.main.dart';
import '../utils/asstra.util.string.dart';
import 'string_input.dart';

const Row noRow = Row();

class KnowledgeFieldSelection extends StatefulWidget {
  final ValueChanged<KnowledgeField> onSelect;
  final Text headline;
  /// if set, only the knowledge fields of this knowledge area can be selected
  final String? knowledgeArea;
  /// if set, only the knowledge fields with the ids given by this function can be selected (overrules [knowledgeArea])
  final List<String> Function()? selectableIds;
  /// if set, the number shown behind each name (the argument is the id of the knowledge field), otherwise the number of its associations
  final int Function(String knowledgeFieldId)? displayedCount;
  final Row headRow;

  const KnowledgeFieldSelection({super.key, required this.onSelect, required this.headline, this.knowledgeArea,
                                 this.selectableIds, this.displayedCount, this.headRow = noRow});

  /// the ids which can be selected, read from the app data (see [selectableIds] and [knowledgeArea])
  List<String> getSelectableIds() {
    if (selectableIds != null) return selectableIds!();
    var area = knowledgeArea;
    if (area == null) return appRuntimeData.knowledgeFields.map((kf) => kf.id).toList();
    return appRuntimeData.getKnowledgeFieldIds(area);
  }

  @override
  State<KnowledgeFieldSelection> createState() => _KnowledgeFieldSelectionState();
}


class _KnowledgeFieldSelectionState extends State<KnowledgeFieldSelection> {
  /// the ids of the knowledge fields shown: filtered by the search text and sorted by the sort mode
  final List<String> knowledgeFieldsToDisplay = List.empty(growable: true);
  // what the user chose in this view: kept here, a parent which builds the selection again does not reset it
  SortMode sortMode = SortMode.standard;
  /// the text the knowledge fields are filtered by
  String searchText = '';

  @override
  void initState() {
    super.initState();
    updateKnowledgeFieldsToDisplay();
  }

  /// a parent which builds a new selection keeps this state: the new widget has its own selectable ids
  @override
  void didUpdateWidget(KnowledgeFieldSelection oldWidget) {
    super.didUpdateWidget(oldWidget);
    updateKnowledgeFieldsToDisplay();
  }

  /// The selectable ids, filtered by the search text and sorted; changes only the list shown, never the selectable ids.
  /// Called when the search text or the sort mode changes, not while building.
  void updateKnowledgeFieldsToDisplay() {
    var ids = [...widget.getSelectableIds()];
    if (searchText.trim().isNotEmpty) {
      ids = ids.where((id) => getNameOf(id).contains(searchText)).toList();
    }
    switch (sortMode) {
      case SortMode.abc:
        ids.sort((a, b) => AssTraStringUtil.abcCompare(getNameOf(a), getNameOf(b)));
      case SortMode.zxy:
        ids.sort((a, b) => AssTraStringUtil.abcCompare(getNameOf(b), getNameOf(a)));
      case SortMode.standard:
        ids.sort((a, b) => getUsageIndexOf(a).compareTo(getUsageIndexOf(b)));
    }
    knowledgeFieldsToDisplay..clear()..addAll(ids);
  }

  @override
  Widget build(BuildContext context) {
    bool showSearchField = widget.getSelectableIds().length > appRuntimeData.appConfigData.getMinListSizeToShowSearchField();

    return Column(children: <Widget>[
      Visibility(visible: widget.headRow != noRow,
                 child: const SizedBox(height: 5)),
      Visibility(visible: widget.headRow != noRow,
                 child: widget.headRow),
      Visibility(visible: widget.headRow != noRow,
          child: const SizedBox(height: 10)),

      Visibility(visible: widget.headline.data!.isNotEmpty,
                 child: const SizedBox(height: 20)),
      Visibility(visible: widget.headline.data!.isNotEmpty,
                 child: widget.headline),
      Visibility(visible: widget.headline.data!.isNotEmpty,
                 child: const SizedBox(height: 20)),

      Visibility(visible: showSearchField, child: const SizedBox(height: 10)),
      Visibility(visible: showSearchField, child: Row(children: [
        const SizedBox(width: 5),
        const Icon(searchIcon, size: 44),
        const SizedBox(width: 5),
        Expanded(child: AsstraStringInput(name: textKeyOrValue, initValue: searchText, onChanged: (value) => {applySearchFilter(value)})),
        Center(child: IconButton(onPressed: onSort, icon: getSortModeIcon()))
      ],)),
      Visibility(visible: showSearchField, child: const SizedBox(height: 10)),

      Expanded(child: Align(
        alignment: Alignment.topCenter,
        child: ListView.builder(
            itemCount: knowledgeFieldsToDisplay.length,
            itemBuilder: (BuildContext context, int index) {
              var id = knowledgeFieldsToDisplay[index];
              var knowledgeField = appRuntimeData.getKnowledgeField(id);
              return Container(
                  height: 50,
                  decoration: BoxDecoration(
                      color: const Color.fromRGBO(220, 220, 220, 1),
                      border: Border.all(
                          color: Colors.purple,
                          width: 1
                      )
                  ),
                  child: InkWell(
                      onTap: () {
                        widget.onSelect(knowledgeField);
                      },
                      splashColor: const Color.fromRGBO(0, 255, 0, 1),
                      radius: 25,
                      child: Row(
                        mainAxisSize: MainAxisSize.max,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Center(child: Text(knowledgeField.knowledgeArea.characters.take(3).toString())),
                          const Center(child: Text(' ', style: standardTextStyle)),
                          Expanded(child: Center(
                              child: Text("${getNameOf(id)} (${getDisplayedCount(id)})",
                                          overflow: TextOverflow.ellipsis,
                                          style: standardTextStyle))),
                          const Center(child: Text(' ', style: standardTextStyle)),
                          Center(child: Icon(knowledgeField.getIcon())),
                        ],
                      )
                  )
              );
            }
        )
      ))]);
  }

  void applySearchFilter(String value) {
    setState(() {
      searchText = value;
      updateKnowledgeFieldsToDisplay();
    });
  }

  void onSort() {
    if (sortMode == SortMode.abc) {
      sortMode = SortMode.zxy;
    } else if (sortMode == SortMode.zxy) {
      sortMode = SortMode.standard;
    } else {
      sortMode = SortMode.abc;
    }

    setState(updateKnowledgeFieldsToDisplay);
  }

  Icon getSortModeIcon() {
    if (sortMode == SortMode.abc) return const Icon(abcSortIcon, size: 44);
    if (sortMode == SortMode.zxy) return const Icon(zxySortIcon, size: 44);
    return const Icon(standardSortIcon, size: 44);
  }

  String getNameOf(String knowledgeFieldId) => appRuntimeData.getKnowledgeField(knowledgeFieldId).getName();

  int getDisplayedCount(String knowledgeFieldId) {
    if (widget.displayedCount != null) return widget.displayedCount!(knowledgeFieldId);
    return appRuntimeData.getKnowledgeField(knowledgeFieldId).keyValuePairs.length;
  }

  int getUsageIndexOf(String knowledgeFieldId) {
    return appRuntimeData.lastValueSetting.getLastKnowledgeUsageOrderAsList().indexWhere((id) => id == knowledgeFieldId);
  }
}
