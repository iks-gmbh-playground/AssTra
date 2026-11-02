import 'dart:io';

import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/4.view.hall.of.fame/do.halloffame.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/do.init.dart';
import 'package:asstra/do.main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// Writes a knowledge field like the app did before the ids were introduced: without field 7.
class LegacyKnowledgeFieldAdapter extends TypeAdapter<KnowledgeField> {
  @override
  final int typeId = 0;

  @override
  KnowledgeField read(BinaryReader reader) => KnowledgeFieldAdapter().read(reader); // no field 7: no id

  @override
  void write(BinaryWriter writer, KnowledgeField obj) {
    writer
      ..writeByte(7)
      ..writeByte(0)..write(obj.knowledgeArea)
      ..writeByte(1)..write(obj.questionTemplateForward)
      ..writeByte(2)..write(obj.questionTemplateBackwards)
      ..writeByte(3)..write(obj.keyName)
      ..writeByte(4)..write(obj.valueName)
      ..writeByte(5)..write(obj.type)
      ..writeByte(6)..write(obj.keyValuePairs);
  }
}

void main() {
  // the assets of the default knowledge fields are loaded on the first start
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;

  setUp(() {
    hiveDir = Directory.systemTemp.createTempSync('asstra_migration_test');
    Hive.init(hiveDir.path);
  });

  tearDown(() async {
    await Hive.close();
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  KnowledgeField field(String area, String key, String value, List<String> keys) {
    var toReturn = KnowledgeField(area, key, value, KnowledgeFieldType.twoWay.name, 'What is <>?', 'Which is <>?');
    for (var k in keys) {
      toReturn.addKeyValuePair(k, 'value of $k');
    }
    return toReturn;
  }

  const capitalName = 'Land - Hauptstadt';
  const continentName = 'Land - Kontinent';
  const goneName = 'Weg - Gone';
  final hallOfFameEntry = HallOfFameEntry(10, 'Me', '2026-10-01', 12345, 'forwards', 10);

  /// persisted data of an app without ids: everything refers to the knowledge fields by their names
  Future<void> writeDataWithoutIds() async {
    Hive.registerAdapter(LegacyKnowledgeFieldAdapter(), override: true);
    Hive.registerAdapter(HallOfFameEntryAdapter(), override: true);

    var knowledge = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
    await knowledge.put(capitalName, field('Geografie', 'Land', 'Hauptstadt', ['Norwegen', 'Schweden', 'Finnland']));
    await knowledge.put(continentName, field('Geografie', 'Land', 'Kontinent', ['Peru', 'China']));

    var hallOfFame = await Hive.openBox<dynamic>(dbBoxNameHallOfFame);
    await hallOfFame.put(capitalName, [hallOfFameEntry]);
    await hallOfFame.put(continentName, <HallOfFameEntry>[]);
    await hallOfFame.put('Geografie', [hallOfFameEntry, hallOfFameEntry]);
    await hallOfFame.put(goneName, [hallOfFameEntry]);

    var learned = AssociationsLearned();
    learned.forwardsLearned[capitalName] = ['Norwegen', 'Schweden'];
    learned.backwardsLearned[capitalName] = ['Norwegen'];
    learned.forwardsLearned[goneName] = ['x'];
    var learnedBox = await Hive.openBox<dynamic>(dbBoxNameAssociationLearned);
    await learnedBox.put(dbBoxNameAssociationLearned, learned.toLegacyString());

    var errors = await Hive.openBox<dynamic>(dbBoxNameRecentErrors);
    await errors.put(capitalName, AssTraRuntimeData.encodeRecentErrors([(key: 'Finnland', reversed: true)]));
    await errors.put(continentName, ['Peru']); // saved before the directions were separated
    await errors.put(goneName, ['x']);

    var properties = await Hive.openBox<dynamic>(dbBoxNameProperties);
    await properties.put(dbEntryLastValueSettings, 'lastKnowledgeUsageOrder=$goneName|$continentName|$capitalName');

    await Hive.close();
    Hive.registerAdapter(KnowledgeFieldAdapter(), override: true);
  }

  KnowledgeField named(AssTraRuntimeData data, String name) => data.knowledgeFields.firstWhere((field) => field.getName() == name);

  group('data without ids', () {
    test('the knowledge fields get an id each, and everything refers to it', () async {
      await writeDataWithoutIds();

      var data = await AssTraDbInit.loadData();

      var capital = named(data, capitalName);
      var continent = named(data, continentName);
      expect(data.knowledgeFields, hasLength(2));
      expect(capital.id, isNotEmpty);
      expect(capital.id, isNot(continent.id));
      expect(capital.keyValuePairs.keys, ['Norwegen', 'Schweden', 'Finnland']);
      expect(data.firstAppStart, isFalse);

      expect(data.associationsLearned.forwardsLearned, {capital.id: ['Norwegen', 'Schweden']});
      expect(data.associationsLearned.backwardsLearned, {capital.id: ['Norwegen']});
      expect(data.recentErrors[capital.id], [(key: 'Finnland', reversed: true)]);
      expect(data.recentErrors[continent.id], [(key: 'Peru', reversed: false), (key: 'Peru', reversed: true)]);
      expect(data.recentErrors.keys.toSet(), {capital.id, continent.id});
      expect(data.appHallOfFameData[capital.id], hasLength(1));
      expect(data.appHallOfFameData[continent.id], isEmpty);
      expect(data.appHallOfFameData['Geografie'], hasLength(2)); // the list of an area is still found by the name of the area
      expect(data.appHallOfFameData.keys.toSet(), {capital.id, continent.id, 'Geografie'});
      expect(data.lastValueSetting.getLastKnowledgeUsageOrderAsList(), [continent.id, capital.id]);
    });

    test('the knowledge fields are saved with their ids and found again at the next start', () async {
      await writeDataWithoutIds();
      var first = await AssTraDbInit.loadData();
      await Hive.close();

      var second = await AssTraDbInit.loadData();

      expect(second.knowledgeFields.map((field) => field.id).toSet(), first.knowledgeFields.map((field) => field.id).toSet());
      expect(named(second, capitalName).id, named(first, capitalName).id);
      expect(second.associationsLearned.forwardsLearned[named(second, capitalName).id], ['Norwegen', 'Schweden']);
      expect(second.recentErrors[named(second, capitalName).id], [(key: 'Finnland', reversed: true)]);
      var box = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
      expect(box.keys.toSet(), second.knowledgeFields.map((field) => field.id).toSet());
      var properties = await Hive.openBox<dynamic>(dbBoxNameProperties);
      expect(properties.get(dbEntryDataVersion), dbDataVersionLearnedAsMap.toString());
    });

    test('a migration which ran before is not done again: later changes stay', () async {
      await writeDataWithoutIds();
      var first = await AssTraDbInit.loadData();
      var capital = named(first, capitalName);
      await first.saveAssociationsLearned(capital.id, false, 'Finnland');
      await Hive.close();

      var second = await AssTraDbInit.loadData();

      expect(second.associationsLearned.forwardsLearned[capital.id], ['Norwegen', 'Schweden', 'Finnland']);
    });

    test('an interrupted migration just runs again and loses nothing', () async {
      await writeDataWithoutIds();
      var first = await AssTraDbInit.loadData();
      var capital = named(first, capitalName);
      await Hive.close();
      // everything was migrated, only the note of it is missing, as after a stop right before it
      var properties = await Hive.openBox<dynamic>(dbBoxNameProperties);
      await properties.delete(dbEntryDataVersion);
      await Hive.close();

      var second = await AssTraDbInit.loadData();

      expect(named(second, capitalName).id, capital.id);
      expect(second.associationsLearned.forwardsLearned, {capital.id: ['Norwegen', 'Schweden']});
      expect(second.associationsLearned.backwardsLearned, {capital.id: ['Norwegen']});
      expect(second.recentErrors[capital.id], [(key: 'Finnland', reversed: true)]);
      expect(second.appHallOfFameData[capital.id], hasLength(1));
      expect(second.lastValueSetting.getLastKnowledgeUsageOrderAsList(),
             [named(second, continentName).id, capital.id]);
    });
  });

  group('a migration interrupted while the knowledge fields are moved to their ids', () {
    test('a field saved under its id and still under its name is one knowledge field, not two', () async {
      await writeDataWithoutIds();
      // stopped after the first field was saved under its id and before its entry under the name was deleted
      var knowledgeBox = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
      var migratedField = KnowledgeField.formString('Geografie\nLand # Hauptstadt\nWas ist <>?\nWelches ist <>?\n'
          'Norwegen # Oslo\nSchweden # Stockholm\nFinnland # Helsinki');
      await knowledgeBox.put(migratedField.id, migratedField);
      await Hive.close();

      var data = await AssTraDbInit.loadData();

      expect(data.knowledgeFields.map((field) => field.getName()), unorderedEquals([capitalName, continentName]));
      var capital = named(data, capitalName);
      expect(capital.id, migratedField.id);
      // everything which referred to the name now refers to the id which was chosen
      expect(data.associationsLearned.forwardsLearned, {capital.id: ['Norwegen', 'Schweden']});
      expect(data.appHallOfFameData[capital.id], hasLength(1));
      expect(data.recentErrors[capital.id], [(key: 'Finnland', reversed: true)]);
      await Hive.close();

      var box = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
      expect(box.keys.toSet(), data.knowledgeFields.map((field) => field.id).toSet());
    });

    test('the same holds at every later start', () async {
      await writeDataWithoutIds();
      var first = await AssTraDbInit.loadData();
      var capital = named(first, capitalName);
      await Hive.close();
      // a leftover entry under the name appears once more, and the note of the migration is missing
      Hive.registerAdapter(LegacyKnowledgeFieldAdapter(), override: true);
      var box = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
      await box.put(capitalName, capital);
      await Hive.close();
      Hive.registerAdapter(KnowledgeFieldAdapter(), override: true);
      var properties = await Hive.openBox<dynamic>(dbBoxNameProperties);
      await properties.delete(dbEntryDataVersion);
      await Hive.close();

      var second = await AssTraDbInit.loadData();

      expect(second.knowledgeFields, hasLength(2));
      expect(named(second, capitalName).id, capital.id);
    });
  });

  group('first start', () {
    test('the default knowledge fields get ids and everything is saved under them', () async {
      var first = await AssTraDbInit.loadData();

      expect(first.firstAppStart, isTrue);
      expect(first.knowledgeFields, hasLength(6));
      var ids = first.knowledgeFields.map((field) => field.id).toSet();
      expect(ids, hasLength(6));
      expect(first.appHallOfFameData.keys.toSet(), {...ids, ...first.getKnowledgeAreas()});
      expect(first.lastValueSetting.getLastKnowledgeUsageOrderAsList().toSet(), ids);
      await Hive.close();

      var second = await AssTraDbInit.loadData();

      expect(second.firstAppStart, isFalse);
      expect(second.knowledgeFields.map((field) => field.id).toSet(), ids);
    });
  });
}
