import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';

import '2.manage.knowledge.base/do.manage.knowledge.base.dart';
import '3.endless.quiz/do.endlessquiz.dart';
import '4.view.hall.of.fame/do.halloffame.dart';
import '5.change.configuration/do.configuration.dart';
import 'common/asstra.constants.dart';
import 'common/utils/asstra.util.string.dart';
import 'do.main.dart';

const resetDB = false;

/// Opens the database and loads everything persisted into [AssTraRuntimeData].
class AssTraDbInit {

  static Future<AssTraRuntimeData> load() async {
    await initDB();
    return loadData();
  }

  /// Loads from the initialized Hive (see [initDB]); data of an older version is migrated first.
  static Future<AssTraRuntimeData> loadData() async {
    registerAdapters();

    AssTraConfig config = await initConfig();
    var knowledgeFieldsLoaded = await initKnowledgeFields();
    List<KnowledgeField> appKnowledgeFieldData = knowledgeFieldsLoaded.fields;
    await migrate(appKnowledgeFieldData, firstAppStart: knowledgeFieldsLoaded.firstAppStart);
    AppLastValueSetting lastValueSettings = await initLastValueSettings(appKnowledgeFieldData);
    Map<String,List<HallOfFameEntry>> appHallOfFameData = await initHallOfFameData(appKnowledgeFieldData);
    EndlessQuizProperties endlessQuizData = await initEndlessQuizData();
    AssociationsLearned associationsLearned = await initAssociationsLearned(appKnowledgeFieldData);

    var runtimeData = AssTraRuntimeData(knowledgeFieldsLoaded.firstAppStart, config, lastValueSettings, appKnowledgeFieldData,
                                        appHallOfFameData, endlessQuizData, associationsLearned);
    runtimeData.recentErrors = await initRecentErrors(appKnowledgeFieldData);
    return runtimeData;
  }

  static Future<void> initDB() async {
    Directory dbDir = await getApplicationDocumentsDirectory();
    Hive.init('${dbDir.path}/$dbFileName');
  }

  /// Deletes everything saved: the way out for an app which cannot start with its data anymore.
  static Future<void> deleteAllData() async {
    const boxNames = [dbBoxNameKnowledge, dbBoxNameHallOfFame, dbBoxNameAssociationLearned,
                      dbBoxNameRecentErrors, dbBoxNameProperties];
    try {
      await Hive.close();
      for (var name in boxNames) {
        await Hive.deleteBoxFromDisk(name); // also boxes which were not opened yet when the start failed
      }
    } catch (exception) {
      // Hive is not initialized if that was what failed at the start
      await initDB();
      for (var name in boxNames) {
        await Hive.deleteBoxFromDisk(name);
      }
    }
  }

  static void registerAdapters() {
    if (! Hive.isAdapterRegistered(KnowledgeFieldAdapter().typeId)) Hive.registerAdapter(KnowledgeFieldAdapter());
    if (! Hive.isAdapterRegistered(HallOfFameEntryAdapter().typeId)) Hive.registerAdapter(HallOfFameEntryAdapter());
  }

  /// Until version 2 the persisted data referred to a knowledge field by its name, which is no identity:
  /// it is shared by knowledge fields of different areas and changes with them. From version 2 on the id of
  /// the knowledge field is used everywhere: as key of the knowledge field, of its hall of fame list and of its
  /// recent errors, in the learned associations and in the usage order of the start dialog.
  /// Every step can be repeated, so the migration may be interrupted at any time and just runs again.
  /// Data of knowledge fields which do not exist anymore is dropped.
  static Future<void> migrate(List<KnowledgeField> knowledgeFields, {required bool firstAppStart}) async {
    var propertiesBox = await Hive.openBox<dynamic>(dbBoxNameProperties);
    int version = int.tryParse('${propertiesBox.get(dbEntryDataVersion) ?? ''}') ?? 1;
    if (version < dbDataVersionFieldIds) {
      if (! firstAppStart) await migrateToFieldIds(knowledgeFields);
      await propertiesBox.put(dbEntryDataVersion, dbDataVersionFieldIds.toString());
    }
    if (version < dbDataVersionLearnedAsMap) {
      await migrateLearnedToMap(knowledgeFields);
      await propertiesBox.put(dbEntryDataVersion, dbDataVersionLearnedAsMap.toString());
    }
  }

  /// Until version 3 the learned associations of all knowledge fields were one string under one key. Now each knowledge
  /// field has its own entry, a map with the keys learned in each direction.
  /// Learned associations which cannot be read anymore (the old format has no escaping) are lost, the app starts anyway.
  static Future<void> migrateLearnedToMap(List<KnowledgeField> knowledgeFields) async {
    var ids = knowledgeFields.map((field) => field.id).toSet();
    var idOfName = {for (var field in knowledgeFields) field.getName(): field.id};
    String? idOf(String key) => idOfName[key] ?? (ids.contains(key) ? key : null);

    var learnedBox = await Hive.openBox<dynamic>(dbBoxNameAssociationLearned);
    var legacy = learnedBox.get(dbBoxNameAssociationLearned);
    if (legacy is! String) return; // nothing saved in the old format, or migrated already
    AssociationsLearned learned = AssociationsLearned();
    try {
      learned = AssociationsLearned.fromLegacyString(legacy);
    } catch (exception) {
      // unreadable: starts empty
    }
    var learnedById = AssociationsLearned();
    learned.forwardsLearned.forEach((name, keys) {
      var id = idOf(name);
      if (id != null) learnedById.forwardsLearned[id] = keys;
    });
    learned.backwardsLearned.forEach((name, keys) {
      var id = idOf(name);
      if (id != null) learnedById.backwardsLearned[id] = keys;
    });
    for (var id in {...learnedById.forwardsLearned.keys, ...learnedById.backwardsLearned.keys}) {
      var saved = learnedById.encode(id);
      if (saved != null) await learnedBox.put(id, saved);
    }
    // last: an interrupted migration finds the old string still there and just runs again
    await learnedBox.delete(dbBoxNameAssociationLearned);
  }

  static Future<void> migrateToFieldIds(List<KnowledgeField> knowledgeFields) async {
    var ids = knowledgeFields.map((field) => field.id).toSet();
    var idOfName = {for (var field in knowledgeFields) field.getName(): field.id};
    /// the id for the key of a box: an old name, or an id of an earlier run of this migration
    String? idOf(String key) => idOfName[key] ?? (ids.contains(key) ? key : null);

    // the knowledge fields themselves (the ids of old ones were created when loading them, now they are saved)
    var knowledgeBox = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
    for (var field in knowledgeFields) {
      await knowledgeBox.put(field.id, field);
    }
    for (var key in knowledgeBox.keys.toList()) {
      if (! ids.contains(key)) await knowledgeBox.delete(key);
    }

    // hall of fame: the lists of knowledge fields move, the lists of areas keep their key, the name of the area
    var hallOfFameBox = await Hive.openBox<dynamic>(dbBoxNameHallOfFame);
    var areas = knowledgeFields.map((field) => field.knowledgeArea).toSet();
    for (var key in hallOfFameBox.keys.toList()) {
      var id = idOfName[key];
      if (id == null) continue;
      await hallOfFameBox.put(id, hallOfFameBox.get(key));
      if (! areas.contains(key)) await hallOfFameBox.delete(key);
    }

    var errorsBox = await Hive.openBox<dynamic>(dbBoxNameRecentErrors);
    for (var key in errorsBox.keys.toList()) {
      var id = idOfName[key];
      if (id == null) continue;
      await errorsBox.put(id, errorsBox.get(key));
      await errorsBox.delete(key);
    }
    for (var key in errorsBox.keys.toList()) {
      if (! ids.contains(key)) await errorsBox.delete(key);
    }

    // the learned associations are migrated to the map format afterwards, see migrateLearnedToMap, and by then use the ids

    var propertiesBox = await Hive.openBox<dynamic>(dbBoxNameProperties);
    var lastValues = propertiesBox.get(dbEntryLastValueSettings) as String?;
    if (lastValues != null) {
      var settings = AppLastValueSetting.fromString(lastValues);
      var order = settings.getLastKnowledgeUsageOrderAsList().map(idOf).whereType<String>().toList();
      settings.setLastKnowledgeUsageOrder(AssTraStringUtil.listToString(order, toListSeparator));
      await propertiesBox.put(dbEntryLastValueSettings, settings.toString());
    }
  }

  static Future<AssTraConfig> initConfig() async {
    var box = await Hive.openBox<dynamic>(dbBoxNameProperties);
    if (resetDB) await box.clear();
    var persistedInstanceString = box.get(dbEntryConfig) as String?;
    persistedInstanceString ??= "";
    return AssTraConfig.fromString(persistedInstanceString);
  }

  static Future<({List<KnowledgeField> fields, bool firstAppStart})> initKnowledgeFields() async {
    var box = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
    if (resetDB) await box.clear();
    List<KnowledgeField> fields = await loadKnowledgeFieldsWithoutDuplicates(box);
    var propertiesBox = await Hive.openBox<dynamic>(dbBoxNameProperties);
    if (resetDB) await propertiesBox.clear();
    bool startedBefore = fields.isNotEmpty || propertiesBox.get(dbEntryStartedBefore) != null;
    bool firstAppStart = false;
    if (! startedBefore) {
      firstAppStart = true;
      var defaultKnowledgeFields = await createDefaultKnowledgeFields();
      for (var element in defaultKnowledgeFields) {
        fields.add(element);
        await box.put(element.id, element);
      }
    }
    await propertiesBox.put(dbEntryStartedBefore, 'true');
    return (fields: fields, firstAppStart: firstAppStart);
  }

  /// A knowledge field saved before the ids were introduced is stored under its name and gets a new id every time it is
  /// read. If the migration was interrupted after a field was saved under its id and before the entry under its name
  /// was deleted, both are in the box. The one saved under its id wins: it is the one the migration has chosen, and
  /// what refers to the field by its name is migrated to it. The leftover entry is deleted.
  static Future<List<KnowledgeField>> loadKnowledgeFieldsWithoutDuplicates(Box<dynamic> box) async {
    var migrated = <KnowledgeField>[];
    var legacy = <dynamic, KnowledgeField>{};
    for (var key in box.keys.toList()) {
      var field = box.get(key) as KnowledgeField;
      if (key == field.id) {
        migrated.add(field);
      } else {
        legacy[key] = field;
      }
    }
    var fields = [...migrated];
    for (var entry in legacy.entries) {
      if (migrated.any((field) => field.hasSameNameAs(entry.value))) {
        await box.delete(entry.key);
      } else {
        fields.add(entry.value);
      }
    }
    return fields;
  }

  static Future<AppLastValueSetting> initLastValueSettings(List<KnowledgeField> appKnowledgeFieldData) async {
    var box = await Hive.openBox<dynamic>(dbBoxNameProperties);
    if (resetDB) await box.clear();
    var persistedInstanceString = box.get(dbEntryLastValueSettings) as String?;
    var knowledgeFieldIdList = appKnowledgeFieldData.map((field) => field.id).toList();
    String listAsString = AssTraStringUtil.listToString(knowledgeFieldIdList, toListSeparator);
    persistedInstanceString ??= "${AppLastValueSetting.lastKnowledgeUsageOrder}=$listAsString";
    return AppLastValueSetting.fromString(persistedInstanceString);
  }

  static Future<Map<String,List<HallOfFameEntry>>> initHallOfFameData(List<KnowledgeField> appKnowledgeFieldData) async {
    var box = await Hive.openBox<dynamic>(dbBoxNameHallOfFame);
    if (resetDB) await box.clear();
    for (var field in appKnowledgeFieldData) {
      if (! box.keys.contains(field.id)) {
        await box.put(field.id, List<HallOfFameEntry>.empty(growable: true));
      }
    }
    var areas = appKnowledgeFieldData.map((e) => e.knowledgeArea).toSet();
    for (var area in areas) {
      if (! box.keys.contains(area)) {
        await box.put(area, List<HallOfFameEntry>.empty(growable: true));
      }
    }
    // drop high score lists of knowledge fields/areas which do not exist anymore
    var validKeys = {...appKnowledgeFieldData.map((e) => e.id), ...areas};
    for (var key in box.keys.toList()) {
      if (! validKeys.contains(key)) await box.delete(key);
    }

    Map<String,List<HallOfFameEntry>> toReturn = {};
    for (var key in box.keys) {
      List<HallOfFameEntry> value = List<HallOfFameEntry>.empty(growable: true);
      List<dynamic> s = box.get(key) as List<dynamic>;
      for (var element in s) { value.add(element as HallOfFameEntry); }
      toReturn[key as String] = value;

    }
    return toReturn;
  }

  static Future<EndlessQuizProperties> initEndlessQuizData() async {
    var box = await Hive.openBox<dynamic>(dbBoxNameProperties);
    if (resetDB) await box.clear();
    var persistedInstanceString = box.get(dbEntryEndlessQuiz) as String?;
    persistedInstanceString ??= "";
    return EndlessQuizProperties.fromString(persistedInstanceString);
  }

  /// one entry per knowledge field id, see [AssociationsLearned.encode]; whatever else is in the box is dropped
  static Future<AssociationsLearned> initAssociationsLearned(List<KnowledgeField> appKnowledgeFieldData) async {
    var box = await Hive.openBox<dynamic>(dbBoxNameAssociationLearned);
    if (resetDB) await box.clear();
    var validIds = appKnowledgeFieldData.map((e) => e.id).toSet();
    AssociationsLearned toReturn = AssociationsLearned();
    for (var key in box.keys.toList()) {
      if (! validIds.contains(key)) {
        await box.delete(key);
        continue;
      }
      try {
        toReturn.decode(key as String, box.get(key));
      } catch (exception) {
        await box.delete(key); // unreadable: the learned state of this knowledge field starts again
      }
    }
    return toReturn;
  }

  static Future<Map<String, List<RecentErrorId>>> initRecentErrors(List<KnowledgeField> appKnowledgeFieldData) async {
    var box = await Hive.openBox<dynamic>(dbBoxNameRecentErrors);
    if (resetDB) await box.clear();
    // drop recent errors of knowledge fields which do not exist anymore
    var validIds = appKnowledgeFieldData.map((e) => e.id).toSet();
    for (var key in box.keys.toList()) {
      if (! validIds.contains(key)) await box.delete(key);
    }

    Map<String, List<RecentErrorId>> toReturn = {};
    for (var id in box.keys) {
      var knowledgeField = appKnowledgeFieldData.firstWhere((field) => field.id == id);
      toReturn[id as String] = AssTraRuntimeData.decodeRecentErrors(box.get(id),
                                                          twoWay: knowledgeField.type == KnowledgeFieldType.twoWay.name);
    }
    return toReturn;
  }

  static Future<String> loadAsset(String filePath) async {
    return rootBundle.loadString(filePath);
  }

  static Future<List<KnowledgeField>> createDefaultKnowledgeFields() async {
    const assets = ['geoLlandErdteil', 'geoLandHauptstadt', 'chemSymbolOrderNumber',
                    'chemNameSymbol', 'chemSymbolGroup', 'abcDE'];
    List<KnowledgeField> toReturn = List<KnowledgeField>.empty(growable: true);
    for (var asset in assets) {
      toReturn.add(KnowledgeField.formString(await loadAsset('assets/defaultKnowledgeFields/$asset.dat')));
    }
    return toReturn;
  }

}
