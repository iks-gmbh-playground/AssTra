import 'dart:io';

import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/do.init.dart';
import 'package:asstra/do.main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  // the assets of the default knowledge fields are loaded on the first start
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;

  setUp(() {
    hiveDir = Directory.systemTemp.createTempSync('asstra_learned_test');
    Hive.init(hiveDir.path);
  });

  tearDown(() async {
    await Hive.close();
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  const tricky = ['1+1=2', 'a|b', 'x#y', 'one - two', 'a###b'];

  test('keys with separators of the old format are saved and loaded again', () async {
    var first = await AssTraDbInit.loadData();
    var id = first.knowledgeFields.first.id;
    for (var key in tricky) {
      await first.saveAssociationsLearned(id, false, key);
    }
    await first.saveAssociationsLearned(id, true, 'x#y');
    await Hive.close();

    var second = await AssTraDbInit.loadData();

    expect(second.associationsLearned.forwardsLearned[id], tricky);
    expect(second.associationsLearned.backwardsLearned[id], ['x#y']);
  });

  group('a change of the associations of a knowledge field', () {
    /// two associations learned and answered wrong in both directions, loaded freshly by the next start
    Future<(AssTraRuntimeData, KnowledgeField, List<String>)> prepare() async {
      var data = await AssTraDbInit.loadData();
      var field = data.knowledgeFields.first;
      var keys = field.keyValuePairs.keys.take(3).toList();
      for (var key in keys) {
        await data.saveAssociationsLearned(field.id, false, key);
        await data.saveAssociationsLearned(field.id, true, key);
        await data.addRecentError(field.id, key, false);
        await data.addRecentError(field.id, key, true);
      }
      return (data, field, keys);
    }

    Future<AssTraRuntimeData> restart(AssTraRuntimeData data) async {
      await Hive.close();
      return AssTraDbInit.loadData();
    }

    test('a new value forgets the learned state and the recent errors of this association only, in memory and saved', () async {
      var (data, field, keys) = await prepare();
      var before = Map.of(field.keyValuePairs);
      field.keyValuePairs[keys[0]] = 'another value';

      var saving = data.saveKnowledgeFieldAfterChange(field, before);
      // the memory is changed before anything is written
      expect(data.associationsLearned.forwardsLearned[field.id], [keys[1], keys[2]]);
      expect(data.associationsLearned.backwardsLearned[field.id], [keys[1], keys[2]]);
      expect(data.recentErrors[field.id]!.map((error) => error.key).toSet(), {keys[1], keys[2]});
      await saving;

      var second = await restart(data);
      var reloaded = second.getKnowledgeField(field.id);
      expect(reloaded.keyValuePairs[keys[0]], 'another value');
      expect(second.associationsLearned.forwardsLearned[field.id], [keys[1], keys[2]]);
      expect(second.associationsLearned.backwardsLearned[field.id], [keys[1], keys[2]]);
      expect(second.recentErrors[field.id]!.map((error) => error.key).toSet(), {keys[1], keys[2]});
    });

    test('a deleted or renamed key is forgotten like a changed value, the same value again keeps everything', () async {
      var (data, field, keys) = await prepare();
      var before = Map.of(field.keyValuePairs);
      var renamedValue = field.keyValuePairs[keys[1]]!;
      field.keyValuePairs.remove(keys[0]);
      field.keyValuePairs.remove(keys[1]);
      field.keyValuePairs['renamed key'] = renamedValue;
      field.keyValuePairs[keys[2]] = before[keys[2]]!; // written again, but unchanged

      await data.saveKnowledgeFieldAfterChange(field, before);

      expect(data.associationsLearned.forwardsLearned[field.id], [keys[2]]);
      expect(data.associationsLearned.backwardsLearned[field.id], [keys[2]]);
      expect(data.getRecentErrors(field.id), [(key: keys[2], reversed: false), (key: keys[2], reversed: true)]);
      var second = await restart(data);
      expect(second.associationsLearned.forwardsLearned[field.id], [keys[2]]);
      expect(second.recentErrors[field.id], [(key: keys[2], reversed: false), (key: keys[2], reversed: true)]);
    });

    test('nothing changed: nothing is forgotten', () async {
      var (data, field, keys) = await prepare();

      await data.saveKnowledgeFieldAfterChange(field, Map.of(field.keyValuePairs));

      expect(data.associationsLearned.forwardsLearned[field.id], keys);
      expect(data.recentErrors[field.id], hasLength(keys.length * 2));
    });

    test('the last recent error gone: the knowledge field has no entry of recent errors anymore', () async {
      var data = await AssTraDbInit.loadData();
      var field = data.knowledgeFields.first;
      var key = field.keyValuePairs.keys.first;
      await data.addRecentError(field.id, key, false);
      var before = Map.of(field.keyValuePairs);
      field.keyValuePairs.remove(key);

      await data.saveKnowledgeFieldAfterChange(field, before);

      expect(data.recentErrors.containsKey(field.id), isFalse);
      var box = await Hive.openBox<dynamic>(dbBoxNameRecentErrors);
      expect(box.containsKey(field.id), isFalse);
    });
  });

  test('deleting the learned state is saved as well, nothing learned leaves no entry', () async {
    var first = await AssTraDbInit.loadData();
    var id = first.knowledgeFields.first.id;
    await first.saveAssociationsLearned(id, false, 'a');
    await first.saveAssociationsLearned(id, true, 'b');
    await first.deleteAssociationsLearnedInDirection(id, forwards: true, backwards: false);
    await Hive.close();

    var second = await AssTraDbInit.loadData();
    expect(second.associationsLearned.forwardsLearned[id], isNull);
    expect(second.associationsLearned.backwardsLearned[id], ['b']);

    await second.deleteAssociationLearned(id, 'b');
    var box = await Hive.openBox<dynamic>(dbBoxNameAssociationLearned);
    expect(box.keys, isEmpty);
  });

  /// the state of an app of data version 2: one string for all knowledge fields
  Future<String> writeLegacyData(String Function(String id) legacy) async {
    var first = await AssTraDbInit.loadData();
    var id = first.knowledgeFields.first.id;
    await Hive.close();
    var learnedBox = await Hive.openBox<dynamic>(dbBoxNameAssociationLearned);
    await learnedBox.clear();
    await learnedBox.put(dbBoxNameAssociationLearned, legacy(id));
    var properties = await Hive.openBox<dynamic>(dbBoxNameProperties);
    await properties.put(dbEntryDataVersion, dbDataVersionFieldIds.toString());
    await Hive.close();
    return id;
  }

  test('the old string is migrated to one entry per knowledge field', () async {
    var id = await writeLegacyData((id) => '$id=Peru|China###$id=Peru');

    var data = await AssTraDbInit.loadData();

    expect(data.associationsLearned.forwardsLearned, {id: ['Peru', 'China']});
    expect(data.associationsLearned.backwardsLearned, {id: ['Peru']});
    var box = await Hive.openBox<dynamic>(dbBoxNameAssociationLearned);
    expect(box.keys.toSet(), {id});
    var properties = await Hive.openBox<dynamic>(dbBoxNameProperties);
    expect(properties.get(dbEntryDataVersion), dbDataVersionLearnedAsMap.toString());
  });

  test('an old string which cannot be read does not stop the start', () async {
    // a key with a # was saved: the old parsing throws a RangeError
    var id = await writeLegacyData((id) => '$id=a#b|c###');
    await Hive.close();

    var data = await AssTraDbInit.loadData();

    expect(data.knowledgeFields, isNotEmpty);
    expect(data.associationsLearned.forwardsLearned, isEmpty);
    var box = await Hive.openBox<dynamic>(dbBoxNameAssociationLearned);
    expect(box.containsKey(dbBoxNameAssociationLearned), isFalse);
    expect(box.containsKey(id), isFalse);
  });

  test('the learned state of a knowledge field which does not exist anymore is dropped', () async {
    var first = await AssTraDbInit.loadData();
    await first.saveAssociationsLearned(first.knowledgeFields.first.id, false, 'a');
    var box = await Hive.openBox<dynamic>(dbBoxNameAssociationLearned);
    await box.put('fgone', {dbLearnedForwards: ['x'], dbLearnedBackwards: <String>[]});
    await box.put('fbroken', 'not a map');
    await Hive.close();

    var second = await AssTraDbInit.loadData();

    expect(second.associationsLearned.forwardsLearned.keys, [first.knowledgeFields.first.id]);
    var reopened = await Hive.openBox<dynamic>(dbBoxNameAssociationLearned);
    expect(reopened.keys.toSet(), {first.knowledgeFields.first.id});
  });

  test('keys and values which would not survive the export file are not valid', () {
    expect(KnowledgeField.isValidKeyOrValue('1+1=2'), isTrue);
    expect(KnowledgeField.isValidKeyOrValue('a|b - c'), isTrue);
    expect(KnowledgeField.isValidKeyOrValue(''), isFalse);
    expect(KnowledgeField.isValidKeyOrValue('   '), isFalse);
    expect(KnowledgeField.isValidKeyOrValue('x#y'), isFalse);
    expect(KnowledgeField.isValidKeyOrValue('two\nlines'), isFalse);
  });

  test('deleting everything lets the app start like the first time', () async {
    var first = await AssTraDbInit.loadData();
    await first.deleteKnowledgeField(first.knowledgeFields.first.id);
    await Hive.close();

    await AssTraDbInit.deleteAllData();
    var data = await AssTraDbInit.loadData();

    expect(data.firstAppStart, isTrue);
    expect(data.knowledgeFields, hasLength(6));
  });

  test('a library emptied by the user stays empty at the next start', () async {
    var first = await AssTraDbInit.loadData();
    expect(first.firstAppStart, isTrue);
    for (var field in List.of(first.knowledgeFields)) {
      await first.deleteKnowledgeField(field.id);
    }
    expect(first.knowledgeFields, isEmpty);
    await Hive.close();

    var second = await AssTraDbInit.loadData();

    expect(second.firstAppStart, isFalse);
    expect(second.knowledgeFields, isEmpty);
    await Hive.close();

    var third = await AssTraDbInit.loadData();
    expect(third.knowledgeFields, isEmpty);
  });

  test('a replaced knowledge field keeps its id and the saved progress of the associations which did not change', () async {
    var first = await AssTraDbInit.loadData();
    var old = first.knowledgeFields.first;
    var id = old.id;
    var keys = old.keyValuePairs.keys.take(3).toList();
    var changedKey = keys[0];
    var goneKey = keys[1];
    var keptKey = keys[2];
    await first.saveAssociationsLearned(id, false, changedKey);
    await first.saveAssociationsLearned(id, false, goneKey);
    await first.saveAssociationsLearned(id, false, keptKey);
    await first.saveAssociationsLearned(id, true, keptKey);
    await first.addRecentError(id, changedKey, false);
    await first.addRecentError(id, keptKey, true);

    var imported = KnowledgeField(old.knowledgeArea, old.keyName, old.valueName, old.type,
                                  old.questionTemplateForward, old.questionTemplateBackwards);
    imported.keyValuePairs.addAll(old.keyValuePairs);
    imported.keyValuePairs.remove(goneKey);
    imported.keyValuePairs[changedKey] = '${old.keyValuePairs[changedKey]} (new)';
    await first.replaceKnowledgeField(id, imported);
    await Hive.close();

    var second = await AssTraDbInit.loadData();
    expect(second.knowledgeFields.map((field) => field.id), unorderedEquals(first.knowledgeFields.map((field) => field.id)));
    expect(second.getKnowledgeField(id).keyValuePairs, imported.keyValuePairs);
    expect(second.associationsLearned.forwardsLearned[id], [keptKey]);
    expect(second.associationsLearned.backwardsLearned[id], [keptKey]);
    expect(second.recentErrors[id], [(key: keptKey, reversed: true)]);
    expect(second.appHallOfFameData.containsKey(id), isTrue);
  });

  test('the defaults are not saved with the configuration: a changed default of a later version reaches the user', () async {
    var first = await AssTraDbInit.loadData();
    expect(first.appConfigData.getNumberOfSubgroupsForMuchKnowledge(), 50);
    first.appConfigData.setMillisToWaitForNewQuest(500);
    await first.saveConfig(first.appConfigData);
    await Hive.close();

    var second = await AssTraDbInit.loadData();
    expect(second.appConfigData.properties.keys, [AssTraConfig.millisToWaitForNewQuest]);
    expect(second.appConfigData.getMillisToWaitForNewQuest(), 500);
  });
}
