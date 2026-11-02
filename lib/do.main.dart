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

  /// whether the association is saved as learned in the direction (false: forwards, true: backwards)
  bool isSavedAsLearned(String knowledgeFieldId, String key, bool reversed) {
    var saved = reversed ? associationsLearned.backwardsLearned[knowledgeFieldId]
                         : associationsLearned.forwardsLearned[knowledgeFieldId];
    return saved?.contains(key) ?? false;
  }

  /// The one rule for "done with training": every association is saved as learned in every direction the
  /// [mode] asks for (a one way field in forwards direction only), see [KnowledgeField.directionsFor].
  bool isLearnedCompletely(KnowledgeField knowledgeField, DirectionMode mode) {
    return knowledgeField.directionsFor(mode).every((reversed) =>
        knowledgeField.keyValuePairs.keys.every((key) => isSavedAsLearned(knowledgeField.id, key, reversed)));
  }

  /// the knowledge field known by the same area and names, null if there is none
  KnowledgeField? findKnowledgeFieldLike(KnowledgeField other) {
    return knowledgeFields.where((field) => field.hasSameNameAs(other)).firstOrNull;
  }

  /// What is shown for a hall of fame list: the name of a knowledge field (its key is the id), the name of an area (its own key).
  String hallOfFameListTitle(String highScoreListKey) {
    return knowledgeFields.where((field) => field.id == highScoreListKey).firstOrNull?.getName() ?? highScoreListKey;
  }

  /// The data in memory changes at once, the returned future completes when everything is written.
  Future<void> deleteKnowledgeField(String knowledgeFieldId) async {
    var knowledgeField = getKnowledgeField(knowledgeFieldId);
    knowledgeFields.remove(knowledgeField);
    appHallOfFameData.remove(knowledgeFieldId);
    bool areaGone = getKnowledgeFieldIds(knowledgeField.knowledgeArea).isEmpty;
    if (areaGone) appHallOfFameData.remove(knowledgeField.knowledgeArea);

    var box = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
    await box.delete(knowledgeFieldId);
    var hallOfFameBox = await Hive.openBox<dynamic>(dbBoxNameHallOfFame);
    await hallOfFameBox.delete(knowledgeFieldId);
    if (areaGone) await hallOfFameBox.delete(knowledgeField.knowledgeArea);
    await deleteAllAssociationsLearned(knowledgeFieldId);
    await removeRecentErrors([knowledgeFieldId]);
  }

  /// An import of a knowledge field which is known already replaces it in place and keeps its id, so everything which
  /// refers to the id stays: learned state, recent errors, hall of fame and usage order. Only what refers to an
  /// association which is gone or has another value now is dropped.
  Future<void> replaceKnowledgeField(String knowledgeFieldId, KnowledgeField imported) async {
    var index = knowledgeFields.indexWhere((field) => field.id == knowledgeFieldId);
    var old = knowledgeFields[index];
    var replacement = KnowledgeField(imported.knowledgeArea, imported.keyName, imported.valueName, imported.type,
                                     imported.questionTemplateForward, imported.questionTemplateBackwards,
                                     id: knowledgeFieldId, keyValuePairs: imported.keyValuePairs);
    knowledgeFields[index] = replacement;
    await saveKnowledgeFieldAfterChange(replacement, old.keyValuePairs);
  }

  /// The keys whose association is gone, is new or has another value now.
  static Set<String> changedKeys(Map<String, String> before, Map<String, String> after) {
    return {...before.keys, ...after.keys}.where((key) => before[key] != after[key]).toSet();
  }

  /// The one rule for every change of the associations of a knowledge field (import, edit, overwrite, delete):
  /// what refers to an association which is gone or has another value now is dropped, the learned state of both
  /// directions and its recent errors; everything else stays. The memory changes at once, the returned future
  /// completes when everything is written.
  /// [before]: the associations before the change, [knowledgeField] holds them after it.
  Future<void> saveKnowledgeFieldAfterChange(KnowledgeField knowledgeField, Map<String, String> before) async {
    var id = knowledgeField.id;
    var changed = changedKeys(before, knowledgeField.keyValuePairs);
    var forwards = associationsLearned.forwardsLearned[id];
    var backwards = associationsLearned.backwardsLearned[id];
    bool learnedChanged = (forwards?.any(changed.contains) ?? false) || (backwards?.any(changed.contains) ?? false);
    forwards?.removeWhere(changed.contains);
    backwards?.removeWhere(changed.contains);
    var staleErrors = (recentErrors[id] ?? const <RecentErrorId>[]).where((error) => changed.contains(error.key)).toList();

    // all three are started before any is awaited: each changes its part of the memory at once, the boxes are independent
    await Future.wait([
      updateKnowledgeField(knowledgeField),
      if (learnedChanged) saveLearnedOf(id),
      if (staleErrors.isNotEmpty) removeRecentErrorIds(id, staleErrors),
    ]);
  }

  Future<void> saveConfig(AssTraConfig appConfigData) async {
    var box = await Hive.openBox<dynamic>(dbBoxNameProperties);
    await box.put(dbEntryConfig, appConfigData.toString());
  }

  Future<void> saveLastValueSetting(AppLastValueSetting lastValueSetting) async {
    var box = await Hive.openBox<dynamic>(dbBoxNameProperties);
    await box.put(dbEntryLastValueSettings, lastValueSetting.toString());
  }

  /// persists a changed property of an already saved knowledge field (no new entry, hall of fame unchanged)
  Future<void> updateKnowledgeField(KnowledgeField knowledgeField) async {
    var box = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
    await box.put(knowledgeField.id, knowledgeField);
  }

  Future<void> saveKnowledgeField(KnowledgeField newKnowledgeField) async {
    bool createHighscoreListForArea = getKnowledgeFieldIds(newKnowledgeField.knowledgeArea).isEmpty;
    knowledgeFields.add(newKnowledgeField);
    var box = await Hive.openBox<dynamic>(dbBoxNameKnowledge);
    await box.put(newKnowledgeField.id, newKnowledgeField);
    await saveHallOfFameHighscoreList(newKnowledgeField.id, List<HallOfFameEntry>.empty(growable: true));
    if (createHighscoreListForArea) await saveHallOfFameHighscoreList(newKnowledgeField.knowledgeArea, List<HallOfFameEntry>.empty(growable: true));
  }

  /// [highScoreListKey]: the id of a knowledge field or the name of a knowledge area
  Future<void> saveHallOfFameHighscoreList(String highScoreListKey, List<HallOfFameEntry> highScorelist) async {
    appHallOfFameData.addEntries({highScoreListKey:highScorelist}.entries);
    var box = await Hive.openBox<dynamic>(dbBoxNameHallOfFame);
    await box.put(highScoreListKey, highScorelist);
  }

  Future<void> saveEndlessQuizData(EndlessQuizProperties quizData) async {
    var box = await Hive.openBox<dynamic>(dbBoxNameProperties);
    await box.put(dbEntryEndlessQuiz, quizData.toString());
  }

  Future<void> saveAssociationsLearned(String knowledgeFieldId, bool backwards, String learnedAssociationKey) async {
    var learnedByField = backwards ? associationsLearned.backwardsLearned : associationsLearned.forwardsLearned;
    var learned = learnedByField.putIfAbsent(knowledgeFieldId, () => List.empty(growable: true));
    if (! learned.contains(learnedAssociationKey)) learned.add(learnedAssociationKey);
    await saveLearnedOf(knowledgeFieldId);
  }

  /// saves the learned state of the knowledge field as it is in memory; nothing learned: nothing saved
  Future<void> saveLearnedOf(String knowledgeFieldId) async {
    var box = await Hive.openBox<dynamic>(dbBoxNameAssociationLearned);
    var saved = associationsLearned.encode(knowledgeFieldId);
    if (saved == null) {
      await box.delete(knowledgeFieldId);
    } else {
      await box.put(knowledgeFieldId, saved);
    }
  }

  Future<void> deleteAllAssociationsLearned(String knowledgeFieldId) async {
    await deleteAssociationsLearnedInDirection(knowledgeFieldId, forwards: true, backwards: true);
  }

  /// deletes the learned state of one or both directions of the knowledge field
  Future<void> deleteAssociationsLearnedInDirection(String knowledgeFieldId, {required bool forwards, required bool backwards}) async {
    if (forwards) associationsLearned.forwardsLearned.remove(knowledgeFieldId);
    if (backwards) associationsLearned.backwardsLearned.remove(knowledgeFieldId);
    await saveLearnedOf(knowledgeFieldId);
  }

  Future<void> deleteAssociationLearned(String knowledgeFieldId, String keyToDelete) async {
    // nothing learned yet in a direction: no list for the knowledge field
    associationsLearned.forwardsLearned[knowledgeFieldId]?.remove(keyToDelete);
    associationsLearned.backwardsLearned[knowledgeFieldId]?.remove(keyToDelete);
    await saveLearnedOf(knowledgeFieldId);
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
    var box = await Hive.openBox<dynamic>(dbBoxNameRecentErrors);
    await box.put(knowledgeFieldId, encodeRecentErrors(errors));
  }

  /// a knowledge field without any recent errors left is dropped
  Future<void> removeRecentErrorIds(String knowledgeFieldId, List<RecentErrorId> errorsToRemove) async {
    var errors = recentErrors[knowledgeFieldId];
    if (errors == null) return;
    errors.removeWhere(errorsToRemove.contains);
    if (errors.isEmpty) recentErrors.remove(knowledgeFieldId);
    var box = await Hive.openBox<dynamic>(dbBoxNameRecentErrors);
    if (errors.isEmpty) {
      await box.delete(knowledgeFieldId);
    } else {
      await box.put(knowledgeFieldId, encodeRecentErrors(errors));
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
        for (var key in saved[dbRecentErrorsForwards] as List<dynamic>? ?? <dynamic>[])(key: key as String, reversed: false),
        for (var key in saved[dbRecentErrorsBackwards] as List<dynamic>? ?? <dynamic>[])(key: key as String, reversed: true),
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
    var box = await Hive.openBox<dynamic>(dbBoxNameRecentErrors);
    await box.deleteAll(knowledgeFieldIds);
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
