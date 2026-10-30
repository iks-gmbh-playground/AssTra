import 'dart:io';

import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/4.view.hall.of.fame/do.halloffame.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/do.init.dart';
import 'package:asstra/do.main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// A knowledge field is identified by its id: the name may be the same in other areas and changes with the names.
void main() {
  late Directory hiveDir;

  setUpAll(() {
    hiveDir = Directory.systemTemp.createTempSync('asstra_identity_test');
    Hive.init(hiveDir.path);
    AssTraDbInit.registerAdapters();
  });

  tearDownAll(() async {
    await Hive.close();
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  KnowledgeField capitals(String area) {
    var field = KnowledgeField(area, 'Country', 'Capital', KnowledgeFieldType.twoWay.name, 'Capital of <>?', 'Country of <>?');
    for (var i = 0; i < 4; i++) {
      field.addKeyValuePair('country $i', 'capital $i');
    }
    return field;
  }

  late AssTraRuntimeData data;
  late KnowledgeField inEurope;
  late KnowledgeField inAsia;

  /// the same name 'Country - Capital' in two areas
  setUp(() async {
    for (var boxName in [dbBoxNameKnowledge, dbBoxNameHallOfFame, dbBoxNameAssociationLearned, dbBoxNameRecentErrors]) {
      await (await Hive.openBox<dynamic>(boxName)).clear();
    }
    inEurope = capitals('Europe');
    inAsia = capitals('Asia');
    data = AssTraRuntimeData(false, AssTraConfig.fromString(''), AppLastValueSetting.fromString(''), [],
        {}, EndlessQuizProperties.fromString(''), AssociationsLearned());
    await data.saveKnowledgeField(inEurope);
    await data.saveKnowledgeField(inAsia);
  });

  group('id', () {
    test('a new id consists of letters and digits and is unique', () {
      var ids = List.generate(500, (_) => KnowledgeField.newId());
      expect(ids.toSet(), hasLength(500));
      for (var id in ids) {
        expect(id, matches(RegExp(r'^f[0-9a-f]{16}$')));
      }
    });

    test('every knowledge field gets its own id, however it is created', () {
      var fromFile = KnowledgeField.formString('Area\nKey # Value\nQuestion <>\n\nk # v\n');
      var other = KnowledgeField.formString('Area\nKey # Value\nQuestion <>\n\nk # v\n');
      expect({inEurope.id, inAsia.id, fromFile.id, other.id, KnowledgeField.empty().id}, hasLength(5));
    });

    test('the id of a knowledge field can be given, the name does not matter', () {
      var field = KnowledgeField('Area', 'Key', 'Value', KnowledgeFieldType.oneWay.name, '', '', id: 'fGiven');
      expect(field.id, 'fGiven');
      expect(field.getName(), 'Key - Value');
    });

    test('knowledge fields in different areas can have the same name', () {
      expect(inEurope.getName(), inAsia.getName());
      expect(inEurope.id, isNot(inAsia.id));
      expect(data.getKnowledgeField(inEurope.id), same(inEurope));
      expect(data.getKnowledgeField(inAsia.id), same(inAsia));
      expect(data.getKnowledgeFieldIds('Europe'), [inEurope.id]);
      expect(data.getKnowledgeFieldIds('Asia'), [inAsia.id]);
    });

    test('knowledge fields are found by area and names, for the import replacing a known one', () {
      expect(data.findKnowledgeFieldLike(capitals('Europe')), same(inEurope));
      expect(data.findKnowledgeFieldLike(capitals('Asia')), same(inAsia));
      expect(data.findKnowledgeFieldLike(capitals('Africa')), isNull);
      var otherNames = KnowledgeField('Europe', 'Country', 'Currency', KnowledgeFieldType.oneWay.name, '', '');
      expect(data.findKnowledgeFieldLike(otherNames), isNull);
    });
  });

  group('everything persisted refers to the id', () {
    test('learned associations of one knowledge field are not those of the other', () async {
      await data.saveAssociationsLearned(inEurope.id, false, 'country 1');
      await data.saveAssociationsLearned(inAsia.id, true, 'country 2');

      expect(data.associationsLearned.forwardsLearned, {inEurope.id: ['country 1']});
      expect(data.associationsLearned.backwardsLearned, {inAsia.id: ['country 2']});
    });

    test('recent errors of one knowledge field are not those of the other', () async {
      await data.addRecentError(inEurope.id, 'country 1', false);
      await data.addRecentError(inEurope.id, 'country 2', true);
      await data.addRecentError(inAsia.id, 'country 3', false);

      expect(data.getRecentErrors(inEurope.id), [(key: 'country 1', reversed: false), (key: 'country 2', reversed: true)]);
      expect(data.getRecentErrors(inAsia.id), [(key: 'country 3', reversed: false)]);
      expect(data.getRecentErrorsTotal(), 3);
      expect(data.getFieldIdsWithRecentErrors(1), [inEurope.id]);

      await data.removeRecentErrorIds(inEurope.id, [(key: 'country 1', reversed: false)]);
      expect(data.getRecentErrors(inEurope.id), [(key: 'country 2', reversed: true)]);
      expect(data.getRecentErrors(inAsia.id), [(key: 'country 3', reversed: false)]);
    });

    test('the field of the recent errors is a reduced copy with the id of the original', () async {
      await data.addRecentError(inAsia.id, 'country 3', false);

      var reduced = data.createRecentErrorsField(inAsia.id);

      expect(reduced.id, inAsia.id);
      expect(reduced.getName(), inAsia.getName());
      expect(reduced.knowledgeArea, 'Asia');
      expect(reduced.keyValuePairs.keys, ['country 3']);
      expect(inAsia.keyValuePairs, hasLength(4));
    });

    test('the hall of fame lists belong to the knowledge fields, the list of an area to the name of the area', () async {
      var entry = HallOfFameEntry(10, 'Me', '2026-10-01', 12345, 'forwards', 10);
      await data.saveHallOfFameHighscoreList(inAsia.id, [entry]);
      await data.saveHallOfFameHighscoreList('Asia', [entry, entry]);

      expect(data.appHallOfFameData[inAsia.id], hasLength(1));
      expect(data.appHallOfFameData[inEurope.id], isEmpty);
      expect(data.appHallOfFameData['Asia'], hasLength(2));
      // what is shown for them
      expect(data.hallOfFameListTitle(inAsia.id), 'Country - Capital');
      expect(data.hallOfFameListTitle(inEurope.id), 'Country - Capital');
      expect(data.hallOfFameListTitle('Asia'), 'Asia');
    });

    test('deleting a knowledge field leaves the one with the same name in another area untouched', () async {
      var entry = HallOfFameEntry(10, 'Me', '2026-10-01', 12345, 'forwards', 10);
      await data.saveHallOfFameHighscoreList(inEurope.id, [entry]);
      await data.saveHallOfFameHighscoreList('Europe', [entry]);
      await data.saveHallOfFameHighscoreList(inAsia.id, [entry]);
      await data.saveHallOfFameHighscoreList('Asia', [entry]);
      await data.saveAssociationsLearned(inEurope.id, false, 'country 1');
      await data.saveAssociationsLearned(inAsia.id, false, 'country 1');
      await data.addRecentError(inEurope.id, 'country 1', false);
      await data.addRecentError(inAsia.id, 'country 1', false);

      await data.deleteKnowledgeField(inAsia.id);

      expect(data.knowledgeFields, [inEurope]);
      expect(data.associationsLearned.forwardsLearned, {inEurope.id: ['country 1']});
      expect(data.recentErrors.keys, [inEurope.id]);
      expect(data.appHallOfFameData.keys.toSet(), {inEurope.id, 'Europe'});

      var knowledgeBox = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
      expect(knowledgeBox.keys.toSet(), {inEurope.id});
      var errorsBox = await Hive.openBox<dynamic>(dbBoxNameRecentErrors);
      expect(errorsBox.keys.toSet(), {inEurope.id});
    });

    test('the knowledge fields are saved under their ids and read again with them', () async {
      var box = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
      expect(box.keys.toSet(), {inEurope.id, inAsia.id});
      expect((box.get(inAsia.id) as KnowledgeField).id, inAsia.id);
      expect((box.get(inAsia.id) as KnowledgeField).knowledgeArea, 'Asia');
    });
  });
}
