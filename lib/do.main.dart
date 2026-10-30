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
  /// for each knowledge field id the associations answered wrong, per key and direction (until removed)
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

  /// the ids of the knowledge fields of the area
  List<String> getKnowledgeFieldIds(String knowledgeArea) {
    return knowledgeFields.where((field) => field.knowledgeArea == knowledgeArea).map((field) => field.id).toList();
  }

  KnowledgeField getKnowledgeField(String knowledgeFieldId) {
    return knowledgeFields.firstWhere((field) => field.id == knowledgeFieldId);
  }

  /// the knowledge field known by the same area and names, null if there is none
  KnowledgeField? findKnowledgeFieldLike(KnowledgeField other) {
    return knowledgeFields.where((field) => field.hasSameNameAs(other)).firstOrNull;
  }

  /// What is shown for a hall of fame list: the name of a knowledge field (its key is the id), the name of an area (its own key).
  String hallOfFameListTitle(String highScoreListKey) {
    return knowledgeFields.where((field) => field.id == highScoreListKey).firstOrNull?.getName() ?? highScoreListKey;
  }

  Future<void> deleteKnowledgeField(String knowledgeFieldId) async {
    var box = await Hive.openBox(dbBoxNameKnowledge);
    box.delete(knowledgeFieldId);
    var knowledgeField = getKnowledgeField(knowledgeFieldId);
    knowledgeFields.remove(knowledgeField);
    var hallOfFameBox = await Hive.openBox(dbBoxNameHallOfFame);
    appHallOfFameData.remove(knowledgeFieldId);
    hallOfFameBox.delete(knowledgeFieldId);
    if (getKnowledgeFieldIds(knowledgeField.knowledgeArea).isEmpty) {
      appHallOfFameData.remove(knowledgeField.knowledgeArea);
      hallOfFameBox.delete(knowledgeField.knowledgeArea);
    }
    deleteAllAssociationsLearned(knowledgeFieldId);
    removeRecentErrors([knowledgeFieldId]);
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
    box.put(knowledgeField.id, knowledgeField);
  }

  Future<void> saveKnowledgeField(KnowledgeField newKnowledgeField) async {
    bool createHighscoreListForArea = getKnowledgeFieldIds(newKnowledgeField.knowledgeArea).isEmpty;
    knowledgeFields.add(newKnowledgeField);
    var box = await Hive.openBox(dbBoxNameKnowledge);
    box.put(newKnowledgeField.id, newKnowledgeField);
    saveHallOfFameHighscoreList(newKnowledgeField.id, List<HallOfFameEntry>.empty(growable: true));
    if (createHighscoreListForArea) saveHallOfFameHighscoreList(newKnowledgeField.knowledgeArea, List<HallOfFameEntry>.empty(growable: true));
  }

  /// [highScoreListKey]: the id of a knowledge field or the name of a knowledge area
  Future<void> saveHallOfFameHighscoreList(String highScoreListKey, List<HallOfFameEntry> highScorelist) async {
    appHallOfFameData.addEntries({highScoreListKey:highScorelist}.entries);
    var box = await Hive.openBox(dbBoxNameHallOfFame);
    box.put(highScoreListKey, highScorelist);
  }

  Future<void> saveEndlessQuizData(EndlessQuizProperties quizData) async {
    var box = await Hive.openBox(dbBoxNameProperties);
    box.delete(dbEntryEndlessQuiz);
    box.put(dbEntryEndlessQuiz, quizData.toString());
  }

  Future<void> saveAssociationsLearned(String knowledgeFieldId, bool backwards, String learnedAssociationKey) async {
    String key = knowledgeFieldId;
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


  Future<void> deleteAllAssociationsLearned(String knowledgeFieldId) async {
    associationsLearned.forwardsLearned.remove(knowledgeFieldId);
    associationsLearned.backwardsLearned.remove(knowledgeFieldId);
    var box = await Hive.openBox(dbBoxNameAssociationLearned);
    box.delete(dbBoxNameAssociationLearned);
    box.put(dbBoxNameAssociationLearned, associationsLearned.toString());
  }

  /// deletes the learned state of one or both directions of the knowledge field
  Future<void> deleteAssociationsLearnedInDirection(String knowledgeFieldId, {required bool forwards, required bool backwards}) async {
    if (forwards) associationsLearned.forwardsLearned.remove(knowledgeFieldId);
    if (backwards) associationsLearned.backwardsLearned.remove(knowledgeFieldId);
    var box = await Hive.openBox(dbBoxNameAssociationLearned);
    box.delete(dbBoxNameAssociationLearned);
    box.put(dbBoxNameAssociationLearned, associationsLearned.toString());
  }

  Future<void> deleteAssociationLearned(String knowledgeFieldId, String keyToDelete) async {
    // nothing learned yet in a direction: no list for the knowledge field
    associationsLearned.forwardsLearned[knowledgeFieldId]?.remove(keyToDelete);
    associationsLearned.backwardsLearned[knowledgeFieldId]?.remove(keyToDelete);
    var box = await Hive.openBox(dbBoxNameAssociationLearned);
    box.delete(dbBoxNameAssociationLearned);
    box.put(dbBoxNameAssociationLearned, associationsLearned.toString());
  }

  /// the recent errors whose key still exists in the knowledge field
  List<RecentErrorId> getRecentErrors(String knowledgeFieldId) {
    var errors = recentErrors[knowledgeFieldId];
    if (errors == null || ! knowledgeFields.any((field) => field.id == knowledgeFieldId)) return List.empty();
    var knowledgeField = getKnowledgeField(knowledgeFieldId);
    return errors.where((error) => knowledgeField.doesKeyExist(error.key)).toList();
  }

  bool hasRecentError(String knowledgeFieldId, String key, bool reversed) {
    return recentErrors[knowledgeFieldId]?.contains((key: key, reversed: reversed)) ?? false;
  }

  int getRecentErrorsTotal() {
    return recentErrors.keys.map((id) => getRecentErrors(id).length).fold(0, (a, b) => a + b);
  }

  /// ids of the knowledge fields with more recent errors than [minExclusive]
  List<String> getFieldIdsWithRecentErrors(int minExclusive) {
    return recentErrors.keys.where((id) => getRecentErrors(id).length > minExclusive).toList();
  }

  /// a copy of the knowledge field reduced to the keys with a recent error (in any direction), with the same id
  KnowledgeField createRecentErrorsField(String knowledgeFieldId) {
    var original = getKnowledgeField(knowledgeFieldId);
    var toReturn = KnowledgeField(original.knowledgeArea, original.keyName, original.valueName, original.type,
                                  original.questionTemplateForward, original.questionTemplateBackwards, id: original.id);
    for (var key in getRecentErrors(knowledgeFieldId).map((error) => error.key).toSet()) {
      toReturn.addKeyValuePair(key, original.keyValuePairs[key]!);
    }
    return toReturn;
  }

  Future<void> addRecentError(String knowledgeFieldId, String key, bool reversed) async {
    var errors = recentErrors.putIfAbsent(knowledgeFieldId, () => List.empty(growable: true));
    var error = (key: key, reversed: reversed);
    if (errors.contains(error)) return;
    errors.add(error);
    var box = await Hive.openBox(dbBoxNameRecentErrors);
    box.put(knowledgeFieldId, encodeRecentErrors(errors));
  }

  /// a knowledge field without any recent errors left is dropped
  Future<void> removeRecentErrorIds(String knowledgeFieldId, List<RecentErrorId> errorsToRemove) async {
    var errors = recentErrors[knowledgeFieldId];
    if (errors == null) return;
    errors.removeWhere(errorsToRemove.contains);
    if (errors.isEmpty) recentErrors.remove(knowledgeFieldId);
    var box = await Hive.openBox(dbBoxNameRecentErrors);
    if (errors.isEmpty) {
      box.delete(knowledgeFieldId);
    } else {
      box.put(knowledgeFieldId, encodeRecentErrors(errors));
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

  Future<void> removeRecentErrors(List<String> knowledgeFieldIds) async {
    for (var id in knowledgeFieldIds) {
      recentErrors.remove(id);
    }
    var box = await Hive.openBox(dbBoxNameRecentErrors);
    box.deleteAll(knowledgeFieldIds);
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
