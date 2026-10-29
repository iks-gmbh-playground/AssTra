
import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:hive/hive.dart';

import '2.manage.knowledge.base/do.manage.knowledge.base.dart';
import '3.endless.quiz/do.endlessquiz.dart';
import '4.view.hall.of.fame/do.halloffame.dart';
import '5.change.configuration/do.configuration.dart';
import 'common/asstra.constants.dart';
import 'common/do.dart';
import 'common/utils/asstra.util.string.dart';

/// An association answered wrong in one direction: [reversed] means the value was asked and the key was the answer.
typedef RecentErrorId = ({String key, bool reversed});

class AssTraRuntimeData {
  bool firstAppStart;
  AssTraConfig appConfigData;
  AppLastValueSetting lastValueSetting;
  List<KnowledgeField> knowledgeFields;
  Map<String,List<HallOfFameEntry>> appHallOfFameData;
  EndlessQuizProperties endlessQuizData;
  AssociationsLearned associationsLearned;
  /// for each KnowledgeFieldName the associations answered wrong, per key and direction (until removed)
  Map<String, List<RecentErrorId>> recentErrors = {};

  AssTraRuntimeData(this.firstAppStart,
                    this.appConfigData,
                    this.lastValueSetting,
                    this.knowledgeFields,
                    this.appHallOfFameData,
                    this.endlessQuizData,
                    this.associationsLearned);

  List<String> getKnowledgeAreas() {
    List<String> toReturn = List.empty(growable: true);
    knowledgeFields.map((field) => field.knowledgeArea)
                         .where((area) => ! toReturn.contains(area))
                         .forEach((area) => toReturn.add(area));
    return toReturn;
  }

  List<KnowledgeField> getAllKnowledgeFields() {
    return knowledgeFields;
  }

  List<String> getKnowledgeFieldNames(String knowledgeArea) {
    List<String> toReturn = List.empty(growable: true);
    knowledgeFields.where((field) => field.knowledgeArea == knowledgeArea)
                         .forEach((field) => toReturn.add(field.getName()));
    return toReturn;
  }

  KnowledgeField getKnowledgeField(String knowledgeFieldName) {
    return knowledgeFields.firstWhere((field) => field.getName() == knowledgeFieldName);
  }

  bool isKnowledgeFieldNew(KnowledgeField newKnowledgeField) {
    try {
      knowledgeFields.firstWhere((element) => element.getName() == newKnowledgeField.getName());
      return false;
    } catch (exception) {
      return true;
    }
  }

  deleteKnowledgeField(String knowledgeFieldName, context, bool withMessage) async {
    var box = await Hive.openBox(dbBoxNameKnowledge);
    box.delete(knowledgeFieldName);
    var knowledgeField = getKnowledgeField(knowledgeFieldName);
    knowledgeFields.remove(knowledgeField);
    var hallOfFameBox = await Hive.openBox(dbBoxNameHallOfFame);
    appHallOfFameData.remove(knowledgeFieldName);
    hallOfFameBox.delete(knowledgeFieldName);
    if (getKnowledgeFieldNames(knowledgeField.knowledgeArea).isEmpty) {
      appHallOfFameData.remove(knowledgeField.knowledgeArea);
      hallOfFameBox.delete(knowledgeField.knowledgeArea);
    }
    deleteAllAssociationsLearned(knowledgeFieldName);
    removeRecentErrors([knowledgeFieldName]);
    if (withMessage) AssTraDialogUtil.showInfoBox(context, "Note", "Knowledge field *$knowledgeFieldName* has been deleted.");
  }

  Future<void> saveConfig(AssTraConfig appConfigData) async {
    var box = await Hive.openBox(dbBoxNameProperties);
    box.delete(dbEntryConfig);
    box.put(dbEntryConfig, appConfigData.toString());
  }

  Future<void> saveLastValueSetting(AppLastValueSetting lastValueSetting) async {
    var box = await Hive.openBox(dbBoxNameProperties);
    box.delete(dbEntryLastValueSettings);
    box.put(dbEntryLastValueSettings, lastValueSetting.toString());
  }

  /// persists a changed property of an already saved knowledge field (no new entry, hall of fame unchanged)
  Future<void> updateKnowledgeField(KnowledgeField knowledgeField) async {
    var box = await Hive.openBox(dbBoxNameKnowledge);
    box.put(knowledgeField.getName(), knowledgeField);
  }

  Future<void> saveKnowledgeField(KnowledgeField newKnowledgeField) async {
    bool createHighscoreListForArea = getKnowledgeFieldNames(newKnowledgeField.knowledgeArea).isEmpty;
    knowledgeFields.add(newKnowledgeField);
    var box = await Hive.openBox(dbBoxNameKnowledge);
    box.put(newKnowledgeField.getName(), newKnowledgeField);
    saveHallOfFameHighscoreList(newKnowledgeField.getName(), List<HallOfFameEntry>.empty(growable: true));
    if (createHighscoreListForArea) saveHallOfFameHighscoreList(newKnowledgeField.knowledgeArea, List<HallOfFameEntry>.empty(growable: true));
  }

  Future<void> saveHallOfFameHighscoreList(String newKnowledgeFieldName, List<HallOfFameEntry> highScorelist) async {
    appHallOfFameData.addEntries({newKnowledgeFieldName:highScorelist}.entries);
    var box = await Hive.openBox(dbBoxNameHallOfFame);
    box.put(newKnowledgeFieldName, highScorelist);
  }

  Future<void> saveEndlessQuizData(EndlessQuizProperties quizData) async {
    var box = await Hive.openBox(dbBoxNameProperties);
    box.delete(dbEntryEndlessQuiz);
    box.put(dbEntryEndlessQuiz, quizData.toString());
  }

  Future<void> saveAssociationsLearned(String knowledgeFieldName, bool backwards, String learnedAssociationKey) async {
    String key = knowledgeFieldName;
    if (backwards) {
      if ( ! associationsLearned.backwardsLearned.containsKey(key)) {
        List<String> value = List.empty(growable: true);
        associationsLearned.backwardsLearned.addEntries({key:value}.entries);
      }
      associationsLearned.backwardsLearned[key]?.add(learnedAssociationKey);
    } else {
      if ( ! associationsLearned.forwardsLearned.containsKey(key)) {
        List<String> value = List.empty(growable: true);
        associationsLearned.forwardsLearned.addEntries({key: value}.entries);
      }
      associationsLearned.forwardsLearned[key]?.add(learnedAssociationKey);
    }

    var box = await Hive.openBox(dbBoxNameAssociationLearned);
    box.delete(dbBoxNameAssociationLearned);
    box.put(dbBoxNameAssociationLearned, associationsLearned.toString());
  }


  Future<void> deleteAllAssociationsLearned(String knowledgeFieldName) async {
    associationsLearned.forwardsLearned.remove(knowledgeFieldName);
    associationsLearned.backwardsLearned.remove(knowledgeFieldName);
    var box = await Hive.openBox(dbBoxNameAssociationLearned);
    box.delete(dbBoxNameAssociationLearned);
    box.put(dbBoxNameAssociationLearned, associationsLearned.toString());
  }

  /// deletes the learned state of one or both directions of the knowledge field
  Future<void> deleteAssociationsLearnedInDirection(String knowledgeFieldName, {required bool forwards, required bool backwards}) async {
    if (forwards) associationsLearned.forwardsLearned.remove(knowledgeFieldName);
    if (backwards) associationsLearned.backwardsLearned.remove(knowledgeFieldName);
    var box = await Hive.openBox(dbBoxNameAssociationLearned);
    box.delete(dbBoxNameAssociationLearned);
    box.put(dbBoxNameAssociationLearned, associationsLearned.toString());
  }

  Future<void> deleteAssociationLearned(String knowledgeFieldName, String keyToDelete) async {
    // nothing learned yet in a direction: no list for the knowledge field
    associationsLearned.forwardsLearned[knowledgeFieldName]?.remove(keyToDelete);
    associationsLearned.backwardsLearned[knowledgeFieldName]?.remove(keyToDelete);
    var box = await Hive.openBox(dbBoxNameAssociationLearned);
    box.delete(dbBoxNameAssociationLearned);
    box.put(dbBoxNameAssociationLearned, associationsLearned.toString());
  }

  /// the recent errors whose key still exists in the knowledge field
  List<RecentErrorId> getRecentErrors(String knowledgeFieldName) {
    var errors = recentErrors[knowledgeFieldName];
    if (errors == null || ! knowledgeFields.any((field) => field.getName() == knowledgeFieldName)) return List.empty();
    var knowledgeField = getKnowledgeField(knowledgeFieldName);
    return errors.where((error) => knowledgeField.doesKeyExist(error.key)).toList();
  }

  bool hasRecentError(String knowledgeFieldName, String key, bool reversed) {
    return recentErrors[knowledgeFieldName]?.contains((key: key, reversed: reversed)) ?? false;
  }

  int getRecentErrorsTotal() {
    return recentErrors.keys.map((name) => getRecentErrors(name).length).fold(0, (a, b) => a + b);
  }

  /// names of the knowledge fields with more recent errors than [minExclusive]
  List<String> getFieldNamesWithRecentErrors(int minExclusive) {
    return recentErrors.keys.where((name) => getRecentErrors(name).length > minExclusive).toList();
  }

  /// a copy of the knowledge field reduced to the keys with a recent error (in any direction), with the same name
  KnowledgeField createRecentErrorsField(String knowledgeFieldName) {
    var original = getKnowledgeField(knowledgeFieldName);
    var toReturn = KnowledgeField(original.knowledgeArea, original.keyName, original.valueName, original.type,
                                  original.questionTemplateForward, original.questionTemplateBackwards);
    for (var key in getRecentErrors(knowledgeFieldName).map((error) => error.key).toSet()) {
      toReturn.addKeyValuePair(key, original.keyValuePairs[key]!);
    }
    return toReturn;
  }

  Future<void> addRecentError(String knowledgeFieldName, String key, bool reversed) async {
    var errors = recentErrors.putIfAbsent(knowledgeFieldName, () => List.empty(growable: true));
    var error = (key: key, reversed: reversed);
    if (errors.contains(error)) return;
    errors.add(error);
    var box = await Hive.openBox(dbBoxNameRecentErrors);
    box.put(knowledgeFieldName, encodeRecentErrors(errors));
  }

  /// a knowledge field without any recent errors left is dropped
  Future<void> removeRecentErrorIds(String knowledgeFieldName, List<RecentErrorId> errorsToRemove) async {
    var errors = recentErrors[knowledgeFieldName];
    if (errors == null) return;
    errors.removeWhere(errorsToRemove.contains);
    if (errors.isEmpty) recentErrors.remove(knowledgeFieldName);
    var box = await Hive.openBox(dbBoxNameRecentErrors);
    if (errors.isEmpty) {
      box.delete(knowledgeFieldName);
    } else {
      box.put(knowledgeFieldName, encodeRecentErrors(errors));
    }
  }

  /// the keys per direction, a key alone would not tell its direction
  static Map<String, List<String>> encodeRecentErrors(List<RecentErrorId> errors) {
    return {
      dbRecentErrorsForwards: errors.where((error) => ! error.reversed).map((error) => error.key).toList(),
      dbRecentErrorsBackwards: errors.where((error) => error.reversed).map((error) => error.key).toList(),
    };
  }

  /// Errors saved before the directions were separated are a plain list of keys: as their direction is unknown,
  /// they count for both directions (forwards only for a one way knowledge field).
  static List<RecentErrorId> decodeRecentErrors(dynamic saved, {required bool twoWay}) {
    if (saved is Map) {
      return [
        for (var key in saved[dbRecentErrorsForwards] ?? []) (key: key as String, reversed: false),
        for (var key in saved[dbRecentErrorsBackwards] ?? []) (key: key as String, reversed: true),
      ];
    }
    return [
      for (var key in saved as List) ...[
        (key: key as String, reversed: false),
        if (twoWay) (key: key, reversed: true),
      ],
    ];
  }

  Future<void> removeRecentErrors(List<String> knowledgeFieldNames) async {
    for (var name in knowledgeFieldNames) {
      recentErrors.remove(name);
    }
    var box = await Hive.openBox(dbBoxNameRecentErrors);
    box.deleteAll(knowledgeFieldNames);
  }
}

class AppLastValueSetting extends PersistentProperties {
  static const String lastKnowledgeFieldAction = 'lastKnowledgeFieldAction';
  static const String lastKnowledgeUsageOrder = 'lastKnowledgeUsageOrder';
  static const String lastNumberOfQuestsToPlayInMatch = 'lastNumberOfQuestsToPlayInMatch';
  static const String lastNumberOfSecondsToPlayInRace = 'lastSecondsToPlayInRace';
  static const String lastLibraryFilterMode = 'lastLibraryFilterMode';
  static const String lastStartMode = 'lastStartMode';
  static const String lastDirectionMode = 'lastDirectionMode';
  static const String lastTrainingMode = 'lastTrainingMode';
  static const String lastPlayingMode = 'lastPlayingMode';
  /// stored while nothing was chosen yet, e.g. after a new installation
  static const String noChoice = 'none';

  AppLastValueSetting.fromString(String instanceAsString) {
    addFromStringToMap(instanceAsString, propertySeparator, properties);
  }

  /// name of the last chosen [StartMode], [noChoice] if there is none
  String getLastStartMode() => getStringValue(lastStartMode, noChoice);
  void setLastStartMode(String value) => addProperty(lastStartMode, value);

  /// name of the last chosen [DirectionMode], [noChoice] if there is none
  String getLastDirectionMode() => getStringValue(lastDirectionMode, noChoice);
  void setLastDirectionMode(String value) => addProperty(lastDirectionMode, value);

  /// name of the last chosen [TrainingMode], [noChoice] if there is none
  String getLastTrainingMode() => getStringValue(lastTrainingMode, noChoice);
  void setLastTrainingMode(String value) => addProperty(lastTrainingMode, value);

  /// name of the last chosen [PlayingMode], [noChoice] if there is none
  String getLastPlayingMode() => getStringValue(lastPlayingMode, noChoice);
  void setLastPlayingMode(String value) => addProperty(lastPlayingMode, value);

  String getLastLibraryFilterMode() {
    return getStringValue(lastLibraryFilterMode, "area");
  }

  void setLastLibraryFilterMode(String value) {
    addProperty(lastLibraryFilterMode, value);
  }

  int getLastNumberOfSecondsToPlayInRace() {
    return getIntValue(lastNumberOfSecondsToPlayInRace, 60);
  }

  void setLastNumberOfSecondsToPlayInRace(String value) {
    addProperty(lastNumberOfSecondsToPlayInRace, value);
  }

  int getLastNumberOfQuestsToPlayInMatch() {
    return getIntValue(lastNumberOfQuestsToPlayInMatch, 100);
  }

  void setLastNumberOfQuestsToPlayInMatch(String value) {
    addProperty(lastNumberOfQuestsToPlayInMatch, value);
  }

  void setLastKnowledgeFieldAction(String value) {
    addProperty(lastKnowledgeFieldAction, value);
  }

  String getLastKnowledgeFieldAction() {
    return getStringValue(lastKnowledgeFieldAction, "Import");
  }

  void setLastKnowledgeUsageOrder(String value) {
    addProperty(lastKnowledgeUsageOrder, value);
  }

  String getLastKnowledgeUsageOrder() {
    return getStringValue(lastKnowledgeUsageOrder, "");
  }

  List<String> getLastKnowledgeUsageOrderAsList() {
    return AssTraStringUtil.stringToList(getLastKnowledgeUsageOrder(), toListSeparator);
  }

}
