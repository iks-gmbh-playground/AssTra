import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/widgets/knowledge_field_selection.dart';
import 'package:asstra/do.main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  KnowledgeField field(String keyName, String id) {
    var field = KnowledgeField('Area', keyName, 'Value', 'oneWay', '', '', id: id);
    for (var i = 0; i < 3; i++) {
      field.addKeyValuePair('key $i', 'value $i');
    }
    return field;
  }

  /// the names are 'b - Value', 'C - Value', 'a - Value'
  List<KnowledgeField> initRuntimeData() {
    var fields = [field('b', 'f1'), field('C', 'f2'), field('a', 'f3')];
    appRuntimeData = AssTraRuntimeData(false,
        AssTraConfig.fromString(''),
        AppLastValueSetting.fromString(''),
        fields,
        {},
        EndlessQuizProperties.fromString(''),
        AssociationsLearned());
    return fields;
  }

  List<String> shownNames(WidgetTester tester) {
    return tester.widgetList<Text>(find.textContaining(' - Value (')).map((text) => text.data!.split(' (').first).toList();
  }

  testWidgets('sorting orders the list shown, upper and lower case letters are equal, the selectable ids stay as they are', (tester) async {
    initRuntimeData();
    var selectable = ['f1', 'f2', 'f3'];
    appRuntimeData.appConfigData.addProperty('minListSizeToShowSearchField', '1'); // the sort button is part of the search row
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: KnowledgeFieldSelection(
        onSelect: (field) {}, headline: const Text('Choose'), selectableIds: () => selectable))));
    await tester.pump();
    expect(shownNames(tester), ['b - Value', 'C - Value', 'a - Value']);

    await tester.tap(find.byIcon(standardSortIcon));
    await tester.pump();
    expect(shownNames(tester), ['a - Value', 'b - Value', 'C - Value']);

    await tester.tap(find.byIcon(abcSortIcon));
    await tester.pump();
    expect(shownNames(tester), ['C - Value', 'b - Value', 'a - Value']);

    expect(selectable, ['f1', 'f2', 'f3']);
  });

  testWidgets('the sort and the search text stay when the page which shows the selection is built again', (tester) async {
    initRuntimeData();
    appRuntimeData.appConfigData.addProperty('minListSizeToShowSearchField', '1');
    Widget page(List<String> selectable) => MaterialApp(home: Scaffold(body: KnowledgeFieldSelection(
        onSelect: (field) {}, headline: const Text('Choose'), selectableIds: () => selectable)));
    await tester.pumpWidget(page(['f1', 'f2', 'f3']));
    await tester.pump();

    await tester.tap(find.byIcon(standardSortIcon));
    await tester.pump();
    // 'b' is in no other name ('Value' has an 'a', so 'a' would not filter)
    await tester.enterText(find.byType(TextFormField), 'b');
    await tester.pump();
    expect(shownNames(tester), ['b - Value']);

    await tester.pumpWidget(page(['f1', 'f2', 'f3'])); // the parent builds its selection again
    await tester.pump();

    expect(shownNames(tester), ['b - Value']); // the text shown in the field still filters the list

    await tester.enterText(find.byType(TextFormField), '');
    await tester.pump();
    expect(shownNames(tester), ['a - Value', 'b - Value', 'C - Value'], reason: 'the chosen alphabetical order is kept');
  });
}
