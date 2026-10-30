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
    AssociationsLearned associationsLearned = await initAssociationsLearned();

    var runtimeData = AssTraRuntimeData(knowledgeFieldsLoaded.firstAppStart, config, lastValueSettings, appKnowledgeFieldData,
                                        appHallOfFameData, endlessQuizData, associationsLearned);
    runtimeData.recentErrors = await initRecentErrors(appKnowledgeFieldData);
    return runtimeData;
  }

  static Future<void> initDB() async {
    Directory dbDir = await getApplicationDocumentsDirectory();
    Hive.init('${dbDir.path}/$dbFileName');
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
    var propertiesBox = await Hive.openBox(dbBoxNameProperties);
    int version = int.tryParse('${propertiesBox.get(dbEntryDataVersion) ?? ''}') ?? 1;
    if (version >= dbDataVersionFieldIds) return;
    if (! firstAppStart) await migrateToFieldIds(knowledgeFields);
    await propertiesBox.put(dbEntryDataVersion, dbDataVersionFieldIds.toString());
  }

  static Future<void> migrateToFieldIds(List<KnowledgeField> knowledgeFields) async {
    var ids = knowledgeFields.map((field) => field.id).toSet();
    var idOfName = {for (var field in knowledgeFields) field.getName(): field.id};
    /// the id for the key of a box: an old name, or an id of an earlier run of this migration
    String? idOf(String key) => idOfName[key] ?? (ids.contains(key) ? key : null);

    // the knowledge fields themselves (the ids of old ones were created when loading them, now they are saved)
    var knowledgeBox = await Hive.openBox(dbBoxNameKnowledge);
    for (var field in knowledgeFields) {
      await knowledgeBox.put(field.id, field);
    }
    for (var key in knowledgeBox.keys.toList()) {
      if (! ids.contains(key)) await knowledgeBox.delete(key);
    }

    // hall of fame: the lists of knowledge fields move, the lists of areas keep their key, the name of the area
    var hallOfFameBox = await Hive.openBox(dbBoxNameHallOfFame);
    var areas = knowledgeFields.map((field) => field.knowledgeArea).toSet();
    for (var key in hallOfFameBox.keys.toList()) {
      var id = idOfName[key];
      if (id == null) continue;
      await hallOfFameBox.put(id, hallOfFameBox.get(key));
      if (! areas.contains(key)) await hallOfFameBox.delete(key);
    }

    var errorsBox = await Hive.openBox(dbBoxNameRecentErrors);
    for (var key in errorsBox.keys.toList()) {
      var id = idOfName[key];
      if (id == null) continue;
      await errorsBox.put(id, errorsBox.get(key));
      await errorsBox.delete(key);
    }
    for (var key in errorsBox.keys.toList()) {
      if (! ids.contains(key)) await errorsBox.delete(key);
    }

    var learnedBox = await Hive.openBox(dbBoxNameAssociationLearned);
    var learned = AssociationsLearned.fromString(learnedBox.get(dbBoxNameAssociationLearned) ?? "");
    Map<String, List<String>> byId(Map<String, List<String>> byKey) =>
        {for (var entry in byKey.entries) if (idOf(entry.key) != null) idOf(entry.key)!: entry.value};
    learned.forwardsLearned = byId(learned.forwardsLearned);
    learned.backwardsLearned = byId(learned.backwardsLearned);
    await learnedBox.put(dbBoxNameAssociationLearned, learned.toString());

    var propertiesBox = await Hive.openBox(dbBoxNameProperties);
    var lastValues = propertiesBox.get(dbEntryLastValueSettings);
    if (lastValues != null) {
      var settings = AppLastValueSetting.fromString(lastValues);
      var order = settings.getLastKnowledgeUsageOrderAsList().map(idOf).whereType<String>().toList();
      settings.setLastKnowledgeUsageOrder(AssTraStringUtil.listToString(order, toListSeparator));
      await propertiesBox.put(dbEntryLastValueSettings, settings.toString());
    }
  }

  static Future<AssTraConfig> initConfig() async {
    var box = await Hive.openBox(dbBoxNameProperties);
    if (resetDB) box.clear();
    var persistedInstanceString = box.get(dbEntryConfig);
    persistedInstanceString ??= "";
    return AssTraConfig.fromString(persistedInstanceString);
  }

  static Future<({List<KnowledgeField> fields, bool firstAppStart})> initKnowledgeFields() async {
    var box = await Hive.openBox(dbBoxNameKnowledge);
    if (resetDB) box.clear();
    List<KnowledgeField> fields = box.values.map((e) => e as KnowledgeField).toList();
    var propertiesBox = await Hive.openBox(dbBoxNameProperties);
    if (resetDB) propertiesBox.clear();
    bool startedBefore = fields.isNotEmpty || propertiesBox.get(dbEntryStartedBefore) != null;
    bool firstAppStart = false;
    if (! startedBefore) {
      firstAppStart = true;
      var defaultKnowledgeFields = await createDefaultKnowledgeFields();
      for (var element in defaultKnowledgeFields) {
        fields.add(element);
        box.put(element.id, element);
      }
    }
    await propertiesBox.put(dbEntryStartedBefore, 'true');
    return (fields: fields, firstAppStart: firstAppStart);
  }

  static Future<AppLastValueSetting> initLastValueSettings(List<KnowledgeField> appKnowledgeFieldData) async {
    var box = await Hive.openBox(dbBoxNameProperties);
    if (resetDB) box.clear();
    var persistedInstanceString = box.get(dbEntryLastValueSettings);
    var knowledgeFieldIdList = appKnowledgeFieldData.map((field) => field.id).toList();
    String listAsString = AssTraStringUtil.listToString(knowledgeFieldIdList, toListSeparator);
    persistedInstanceString ??= "${AppLastValueSetting.lastKnowledgeUsageOrder}=$listAsString";
    return AppLastValueSetting.fromString(persistedInstanceString);
  }

  static Future<Map<String,List<HallOfFameEntry>>> initHallOfFameData(List<KnowledgeField> appKnowledgeFieldData) async {
    var box = await Hive.openBox(dbBoxNameHallOfFame);
    if (resetDB) box.clear();
    for (var field in appKnowledgeFieldData) {
      if (! box.keys.contains(field.id)) {
        box.put(field.id, List<HallOfFameEntry>.empty(growable: true));
      }
    }
    var areas = appKnowledgeFieldData.map((e) => e.knowledgeArea).toSet();
    for (var area in areas) {
      if (! box.keys.contains(area)) {
        box.put(area, List<HallOfFameEntry>.empty(growable: true));
      }
    }
    // drop high score lists of knowledge fields/areas which do not exist anymore
    var validKeys = {...appKnowledgeFieldData.map((e) => e.id), ...areas};
    for (var key in box.keys.toList()) {
      if (! validKeys.contains(key)) box.delete(key);
    }

    Map<String,List<HallOfFameEntry>> toReturn = {};
    for (var key in box.keys) {
      List<HallOfFameEntry> value = List<HallOfFameEntry>.empty(growable: true);
      List<dynamic> s = box.get(key);
      for (var element in s) { value.add(element as HallOfFameEntry); }
      toReturn[key] = value;

    }
    return toReturn;
  }

  static Future<EndlessQuizProperties> initEndlessQuizData() async {
    var box = await Hive.openBox(dbBoxNameProperties);
    if (resetDB) box.clear();
    var persistedInstanceString = box.get(dbEntryEndlessQuiz);
    persistedInstanceString ??= "";
    return EndlessQuizProperties.fromString(persistedInstanceString);
  }

  static Future<AssociationsLearned> initAssociationsLearned() async {
    var box = await Hive.openBox(dbBoxNameAssociationLearned);
    if (resetDB) box.clear();
    var persistedInstanceString = box.get(dbBoxNameAssociationLearned);
    persistedInstanceString ??= "";
    return AssociationsLearned.fromString(persistedInstanceString);
  }

  static Future<Map<String, List<RecentErrorId>>> initRecentErrors(List<KnowledgeField> appKnowledgeFieldData) async {
    var box = await Hive.openBox(dbBoxNameRecentErrors);
    if (resetDB) box.clear();
    // drop recent errors of knowledge fields which do not exist anymore
    var validIds = appKnowledgeFieldData.map((e) => e.id).toSet();
    for (var key in box.keys.toList()) {
      if (! validIds.contains(key)) box.delete(key);
    }

    Map<String, List<RecentErrorId>> toReturn = {};
    for (var id in box.keys) {
      var knowledgeField = appKnowledgeFieldData.firstWhere((field) => field.id == id);
      toReturn[id] = AssTraRuntimeData.decodeRecentErrors(box.get(id),
                                                          twoWay: knowledgeField.type == KnowledgeFieldType.twoWay.name);
    }
    return toReturn;
  }

  static Future<String> loadAsset(String filePath) async {
    return await rootBundle.loadString(filePath);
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
