import 'dart:math';

import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.errors.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';

import '../2.manage.knowledge.base/do.manage.knowledge.base.dart';
import '../3.endless.quiz/do.endlessquiz.dart';
import '../do.main.dart';
import 'do.train_and_play.dart';

/// State and rules of one learn / train / play execution: which associations are asked in which direction,
/// what counts as learned, the quests and their results. It knows nothing about widgets, the view only shows it.
class ExecutionSession {
  final AssTraRuntimeData runtime;
  final List<KnowledgeField> knowledgeFields;
  final ExecConfig execConfig;
  /// the knowledge fields are reduced to the recent errors: learned state is neither used nor persisted
  final bool recentErrorsMode;
  final Random random;
  final bool isPlaying;
  final bool isLearning;
  final bool isEndlessQuiz;
  final Map<String,String> keyValueActiveSubgroup = {};
  final Map<String,String> keyValuePassiveSubgroup = {};
  final Map<String,int> wrongAnswered = {};
  final Map<String, int> keysNumberCorrectlyAnsweredInSequence = {};
  final Map<String, bool> keysNumberCorrectlyAnsweredDirection = {};
  /// the associations learned in this execution in at least one direction, each of them once
  final Set<String> learnedAssociationKeysThisSession = {};
  /// keys learned in this execution per direction, also in recent errors mode where nothing is saved
  final Set<String> learnedForwardsThisSession = {};
  final Set<String> learnedBackwardsThisSession = {};
  /// the wrong answers of this execution not answered correctly since, per association and direction
  final List<WrongAssociation> wrongAssociationsThisSession = List.empty(growable: true);
  /// knowledge field id -> association key and direction -> whether its last quest in this direction was answered correctly
  final Map<String, Map<RecentErrorId, bool>> lastAnswerOkThisSession = {};
  bool answerRevealed = false; // learning only: the correct answer of the current quest is shown
  QuestData questData = QuestData('', '', '', List.empty(), '', false);
  int activeSubgroupSize = -1;
  int startTimestamp = -1;
  /// when the app went to the background, null while it is in the foreground
  int? pausedAt;
  int questCounter = 0;
  int questOkCounter = 0;
  bool countNewStateCallAsNewQuest = true;
  /// race: the time still left to play
  Duration timerDuration = const Duration(seconds: -1);
  /// race: the time is up, the execution is over
  bool timeIsUp = false;
  List<String> keysInLastQuest = List.empty();

  ExecutionSession(this.runtime, {required this.knowledgeFields, required this.execConfig, this.recentErrorsMode = false, Random? random})
      : random = random ?? Random(),
        isPlaying = execConfig.startMode == StartMode.playing,
        isLearning = execConfig.startMode == StartMode.learning,
        isEndlessQuiz = execConfig is EndlessQuizConfig {
    keyValuePassiveSubgroup.addAll(findNotYetLearnedAssociations());
    startTimestamp = DateTime.now().millisecondsSinceEpoch;
    switch (execConfig) {
      case TrainingConfig(:var trainingMode) || LearningConfig(:var trainingMode):
        activeSubgroupSize = getActiveSubgroupSize(trainingMode);
      case RaceConfig(:var seconds):
        timerDuration = Duration(seconds: seconds);
      default:
        break;
    }
    fillUpActiveSubgroupIfNeeded();
  }

  bool get isRace => execConfig is RaceConfig;

  int getActiveSubgroupSize(TrainingMode trainingMode) {
    if (trainingMode == TrainingMode.muchKnowledge) {
      return runtime.appConfigData.getNumberOfSubgroupsForMuchKnowledge();
    } else if (trainingMode == TrainingMode.someKnowledge) {
      return runtime.appConfigData.getNumberOfSubgroupsForSomeKnowledge();
    } else {
      return runtime.appConfigData.getNumberOfSubgroupsForLittleKnowledge();
    }
  }

  bool fillUpActiveSubgroupIfNeeded() {
    if (isPlaying) {
      if (keyValueActiveSubgroup.isEmpty) {
        keyValueActiveSubgroup.addAll(knowledgeFields.elementAt(0).keyValuePairs);
      }
    } else {
      if (keyValuePassiveSubgroup.isEmpty) return false;
      while (keyValueActiveSubgroup.length < activeSubgroupSize && keyValuePassiveSubgroup.isNotEmpty) {
        transferOneRandomEntryFromPassiveIntoActiveSubgroup();
      }
    }
    return true;
  }

  void transferOneRandomEntryFromPassiveIntoActiveSubgroup() {
    var randomIndex = random.nextInt(keyValuePassiveSubgroup.length);
    var key = keyValuePassiveSubgroup.keys.elementAt(randomIndex);
    var value = keyValuePassiveSubgroup.remove(key).toString();
    keyValueActiveSubgroup.addEntries({key:value}.entries);
  }

  /// number of associations learned in this execution in the given direction
  int getLearnedThisSession(bool reversed) {
    return (reversed ? learnedBackwardsThisSession : learnedForwardsThisSession).length;
  }

  /// the directions to learn: both for mixed (a one way field has forwards only)
  List<bool> getDirectionsToLearn() => getDirectionsOf(knowledgeFields.elementAt(0));

  /// the directions asked in the field: both for mixed (a one way field has forwards only)
  List<bool> getDirectionsOf(KnowledgeField knowledgeField) => knowledgeField.directionsFor(execConfig.directionMode);

  /// learned in this execution or saved before; recent errors ignore the saved state,
  /// there a direction without a recent error for the key has nothing to learn
  bool isLearnedInDirection(String knowledgeFieldId, String key, bool reversed) {
    if ((reversed ? learnedBackwardsThisSession : learnedForwardsThisSession).contains(key)) return true;
    if (recentErrorsMode) return ! runtime.hasRecentError(knowledgeFieldId, key, reversed);
    return runtime.isSavedAsLearned(knowledgeFieldId, key, reversed);
  }

  bool isLearnedInAllDirections(String knowledgeFieldId, String key) =>
      getDirectionsToLearn().every((reversed) => isLearnedInDirection(knowledgeFieldId, key, reversed));

  /// the direction to ask next: the one still to learn, a random one of both if mixed and nothing is learned yet
  bool chooseDirectionToLearn(String knowledgeFieldId, String key) {
    var open = getDirectionsToLearn().where((reversed) => ! isLearnedInDirection(knowledgeFieldId, key, reversed)).toList();
    if (open.isEmpty) return getDirectionsToLearn().first;
    return open[random.nextInt(open.length)];
  }

  /// recent errors mode only: the recent errors whose last quest in their direction was answered correctly
  List<WrongAssociation> getRemovableRecentErrors() {
    if (! recentErrorsMode) return const [];
    List<WrongAssociation> toReturn = [];
    lastAnswerOkThisSession.forEach((fieldId, lastAnswers) {
      var keyValuePairs = runtime.getKnowledgeField(fieldId).keyValuePairs;
      for (var error in lastAnswers.keys.where((error) => lastAnswers[error]!
          && runtime.hasRecentError(fieldId, error.key, error.reversed))) {
        toReturn.add(WrongAssociation(fieldId, error.key, keyValuePairs[error.key]!, reversed: error.reversed));
      }
    });
    return toReturn;
  }

  Map<String, String> findNotYetLearnedAssociations() {
    Map<String, String> toReturn = {};
    KnowledgeField knowledgeFieldToTrain = knowledgeFields.elementAt(0); // note areas cannot be trained !
    knowledgeFieldToTrain.keyValuePairs.forEach((key, value) => toReturn.addEntries({key:value}.entries));
    // mixed: an association stays until it is learned in both directions, recent errors are trained even if learned before:
    // they stay until their directions with a recent error are learned
    toReturn.removeWhere((key, value) => isLearnedInAllDirections(knowledgeFieldToTrain.id, key));
    return toReturn;
  }

  /// training and learning which found nothing to ask because everything was learned before
  bool isNothingLeftToLearn() {
    return ! isPlaying && ! recentErrorsMode && questCounter == 0;
  }

  /// nothing is left to ask, neither now nor later
  bool hasNothingToAsk() => keyValuePassiveSubgroup.isEmpty && keyValueActiveSubgroup.isEmpty;

  /// forwards or backwards: only this direction is concerned, mixed: both
  ({bool forwards, bool backwards}) getLearnedDirections() {
    var mode = execConfig.directionMode;
    return (forwards: mode != DirectionMode.backwards, backwards: mode != DirectionMode.forwards);
  }

  /// training and learning: the saved learned state of the knowledge field,
  /// for recent errors (never saved) the progress of this execution
  ({int total, int forward, int backward}) getLearnProgress() {
    if (recentErrorsMode) {
      return (total: knowledgeFields.elementAt(0).keyValuePairs.length,
              forward: getLearnedThisSession(false),
              backward: getLearnedThisSession(true));
    }
    var knowledgeFieldId = questData.knowledgeFieldId;
    return (total: runtime.getKnowledgeField(knowledgeFieldId).keyValuePairs.length,
            forward: runtime.associationsLearned.forwardsLearned[knowledgeFieldId]?.length ?? 0,
            backward: runtime.associationsLearned.backwardsLearned[knowledgeFieldId]?.length ?? 0);
  }

  /// the associations asked in this execution, each of them once however many directions or quests it took
  int getTotalAssNumber() {
    return {...wrongAnswered.keys, ...keysNumberCorrectlyAnsweredInSequence.keys, ...learnedAssociationKeysThisSession}.length;
  }

  int getLearnedAssNumber() {
    return learnedAssociationKeysThisSession.length;
  }

  /// the quests asked: a race ended by the time up does not count the quest which was shown but not answered
  int get questsDone {
    bool openQuestShown = ! countNewStateCallAsNewQuest && questCounter > 0 && questData.actualAnswer == null;
    return timeIsUp && openQuestShown ? questCounter - 1 : questCounter;
  }

  /// [durationInMillis]: the time spent, by default since the start of the execution
  ExecResult createResult({int? durationInMillis}) {
    return ExecResult(execConfig, knowledgeFields,
                      durationInMillis ?? DateTime.now().millisecondsSinceEpoch - startTimestamp,
                      questsDone, questOkCounter,
                      getTotalAssNumber(), getLearnedAssNumber(),
                      wrongAssociations: wrongAssociationsThisSession,
                      recentErrorsMode: recentErrorsMode,
                      removableRecentErrors: getRemovableRecentErrors());
  }

  /// The app went to the background: the time until [resume] is no playing time.
  void pause() {
    pausedAt ??= DateTime.now().millisecondsSinceEpoch;
  }

  /// The app is back: the duration of the execution does not include the time it was away.
  void resume() {
    var since = pausedAt;
    if (since == null) return;
    startTimestamp += DateTime.now().millisecondsSinceEpoch - since;
    pausedAt = null;
  }

  /// race: one second less to play, returns whether the time is up now
  bool tickCountdown() {
    if (timeIsUp) return true;
    timerDuration -= const Duration(seconds: 1);
    if (timerDuration.inSeconds <= 0) {
      timerDuration = Duration.zero;
      timeIsUp = true;
    }
    return timeIsUp;
  }

  /// called whenever the view is built: draws the first quest and counts a new quest once
  void beginQuestIfNeeded() {
    if (questCounter == 0) questData = getNextQuestData();
    if (countNewStateCallAsNewQuest) {
      questCounter++;
    }
    countNewStateCallAsNewQuest = false;
  }

  /// The answer of the quest was shown: the association leaves the quests of the game, then the next quest is drawn.
  /// Returns true if the execution is done instead.
  bool finishQuest() {
    bool done;
    if (isPlaying) {
      questData.associationKeys.forEach(keyValueActiveSubgroup.remove);
      done = checkPlayingDone();
    } else {
      done = hasNothingToAsk();
    }
    if (! done) {
      fillUpActiveSubgroupIfNeeded();
      questData = getNextQuestData();
      answerRevealed = false;
      countNewStateCallAsNewQuest = true;
    }
    return done;
  }

  bool checkPlayingDone() {
    return switch (execConfig) {
      MatchConfig(:var quests) => questCounter >= quests,
      RaceConfig() => timeIsUp,
      EndlessQuizConfig() || TrainingConfig() || LearningConfig() => false,
    };
  }

  QuestData getNextQuestData() {
    var index = random.nextInt(knowledgeFields.length);
    KnowledgeField knowledgeField = knowledgeFields.elementAt(index);
    Map<String,String> allKeyValuePairs = {};
    // the answers come from the complete knowledge field, also if the quests are reduced to the recent errors
    var answerSource = recentErrorsMode ? runtime.getKnowledgeField(knowledgeField.id) : knowledgeField;
    allKeyValuePairs.addEntries(answerSource.keyValuePairs.entries);
    var activeKeyValuePairs = keyValueActiveSubgroup;
    // several knowledge fields: the active subgroup holds the first field only, the quest must come from the chosen one
    if (isEndlessQuiz || (isPlaying && knowledgeFields.length > 1)) activeKeyValuePairs = knowledgeField.keyValuePairs;

    String associationKey = drawAssociationKey(activeKeyValuePairs);
    String associationValue = knowledgeField.keyValuePairs[associationKey]!;
    bool reversedDirection = isDirectionReversed(knowledgeField, associationKey);
    List<String> associationKeys = [associationKey];
    String questKey = associationKey;
    String correctAnswer = associationValue;
    List<String> correctAnswers = [associationValue];
    List<String> wrongAnswerCandidates;
    if (reversedDirection) {
      // several keys may share the asked value: the drawn key is the correct answer, the others are never offered as wrong answers
      questKey = associationValue;
      correctAnswer = associationKey;
      correctAnswers = allKeyValuePairs.keys.where((key) => allKeyValuePairs[key] == associationValue).toList();
      wrongAnswerCandidates = allKeyValuePairs.keys.where((key) => allKeyValuePairs[key] != associationValue).toList();
      if (isLearning) associationKeys = findBackwardsLearningGroup(knowledgeField, associationKey);
    } else {
      wrongAnswerCandidates = allKeyValuePairs.values.where((value) => value != associationValue).toSet().toList();
    }
    keysInLastQuest = associationKeys;

    // fields with few distinct values get fewer answers
    wrongAnswerCandidates.shuffle(random);
    // the first wrong answer is the one most similar to the correct answer, the others stay random
    var mostSimilar = AssTraStringUtil.findMostSimilar(correctAnswer, wrongAnswerCandidates);
    if (mostSimilar != null) {
      wrongAnswerCandidates.remove(mostSimilar);
      wrongAnswerCandidates.insert(0, mostSimilar);
    }
    var numberOfWrongAnswers = min(runtime.appConfigData.getNumberOfAnswersInQuest() - 1, wrongAnswerCandidates.length);
    List<String> questAnswers = [correctAnswer, ...wrongAnswerCandidates.take(numberOfWrongAnswers)];

    String question = knowledgeField.getForwardQuestion(questKey);
    if (reversedDirection) question = knowledgeField.getBackwardQuestion(questKey);

    questAnswers.shuffle(random);
    return QuestData(knowledgeField.id, question, questKey,
                     questAnswers, correctAnswer, reversedDirection,
                     associationKeys: associationKeys, correctAnswers: correctAnswers);
  }

  /// not the same association (learning backwards: the same group) twice in a row, if there is an alternative
  String drawAssociationKey(Map<String,String> activeKeyValuePairs) {
    var candidates = activeKeyValuePairs.keys.where((key) => !keysInLastQuest.contains(key)).toList();
    if (candidates.isEmpty) candidates = activeKeyValuePairs.keys.toList();
    return candidates.elementAt(random.nextInt(candidates.length));
  }

  /// Learning backwards asks a value once for all keys sharing it, as far as they are still to be learned backwards.
  /// Their direction is fixed together, so in mixed mode none of them is asked forwards meanwhile.
  List<String> findBackwardsLearningGroup(KnowledgeField knowledgeField, String associationKey) {
    String value = knowledgeField.keyValuePairs[associationKey]!;
    List<String> group = knowledgeField.keyValuePairs.keys.where((key) => key == associationKey
        || (knowledgeField.keyValuePairs[key] == value
            && (keyValueActiveSubgroup.containsKey(key) || keyValuePassiveSubgroup.containsKey(key))
            && ! isLearnedInDirection(knowledgeField.id, key, true)
            && keysNumberCorrectlyAnsweredDirection[key] != false)).toList();
    for (var key in group) {
      keysNumberCorrectlyAnsweredDirection.putIfAbsent(key, () => true);
    }
    return group;
  }

  bool isDirectionReversed(KnowledgeField knowledgeField, String key) {
    if (knowledgeField.isOneWay) return false;
    // games ignore the learned state: a random one of the directions of this field
    if (isPlaying) {
      var directions = getDirectionsOf(knowledgeField);
      return directions[random.nextInt(directions.length)];
    }
    if (keysNumberCorrectlyAnsweredDirection.containsKey(key)) return keysNumberCorrectlyAnsweredDirection[key] as bool;
    return chooseDirectionToLearn(knowledgeField.id, key);
  }

  /// Skipped: counts like a correct answer, the association is learned in the asked direction at once.
  void skipAssociation(String pressedAnswer) {
    questData.actualAnswer = pressedAnswer;
    questOkCounter++;
    recordLastAnswer(true);
    removeResolvedRecentErrors();
    forgetResolvedWrongAssociations();
    for (var key in questData.associationKeys) {
      markLearned(key, questData.directionReversed);
    }
  }

  /// [answerOk] overrides the comparison with the correct answer (learning: the user rates himself).
  void storeAnswer(String actualAnswer, {bool? answerOk}) {
    questData.actualAnswer = actualAnswer;
    answerOk ??= questData.correctAnswer == actualAnswer;
    if (answerOk) questOkCounter++;
    recordLastAnswer(answerOk);
    if (!answerOk) recordWrongAssociations();
    if (answerOk) {
      removeResolvedRecentErrors();
      forgetResolvedWrongAssociations();
    }
    // games never change the learned state, only the endless quiz keeps its score
    if (isEndlessQuiz) {
      saveEndlessQuizResult(answerOk);
    } else if (! isPlaying) {
      storeTrainingResult(answerOk);
    }
  }

  /// collects the associations of the current quest for this session (once per direction until answered correctly),
  /// only a game collects them as recent errors (persistent); the recent errors mode leaves them unchanged
  void recordWrongAssociations() {
    String fieldId = questData.knowledgeFieldId;
    bool reversed = questData.directionReversed;
    for (var key in questData.associationKeys) {
      if (wrongAssociationsThisSession.any((e) => e.knowledgeFieldId == fieldId && e.id == (key: key, reversed: reversed))) continue;
      String value = runtime.getKnowledgeField(fieldId).keyValuePairs[key]!;
      wrongAssociationsThisSession.add(WrongAssociation(fieldId, key, value, reversed: reversed));
      if (isPlaying && ! recentErrorsMode) AssTraErrorReporter.inBackground(runtime.addRecentError(fieldId, key, reversed));
    }
  }

  /// a correct answer or a skip resolves the recent errors of its associations in the asked direction only,
  /// automatically in a game only (recent errors mode keeps them until the results view, where the user removes them)
  void removeResolvedRecentErrors() {
    if (recentErrorsMode || ! isPlaying) return;
    bool reversed = questData.directionReversed;
    AssTraErrorReporter.inBackground(runtime.removeRecentErrorIds(questData.knowledgeFieldId,
        questData.associationKeys.map((key) => (key: key, reversed: reversed)).toList()));
  }

  /// a correct answer or a skip forgets the wrong answers of its associations in the asked direction, as their recent errors go:
  /// the session lists only the errors not answered correctly since (in recent errors mode the recent errors stay until the results view)
  void forgetResolvedWrongAssociations() {
    String fieldId = questData.knowledgeFieldId;
    bool reversed = questData.directionReversed;
    wrongAssociationsThisSession.removeWhere((error) => error.knowledgeFieldId == fieldId
        && error.reversed == reversed && questData.associationKeys.contains(error.key));
  }

  /// a later quest of the same association in the same direction overrides the earlier result
  void recordLastAnswer(bool answerOk) {
    var lastAnswers = lastAnswerOkThisSession.putIfAbsent(questData.knowledgeFieldId, () => {});
    for (var key in questData.associationKeys) {
      lastAnswers[(key: key, reversed: questData.directionReversed)] = answerOk;
    }
  }

  void saveEndlessQuizResult(bool answerOk) {
    EndlessQuizProperties quizData = EndlessQuiz.updatedEndlessQuizData(runtime.endlessQuizData, answerOk);
    AssTraErrorReporter.inBackground(runtime.saveEndlessQuizData(quizData));
  }

  void storeTrainingResult(bool answerOk) {
    for (var key in questData.associationKeys) {
      if ( ! keysNumberCorrectlyAnsweredDirection.containsKey(key)) {
        bool value = questData.directionReversed;
        keysNumberCorrectlyAnsweredDirection.addEntries({key:value}.entries);
      }

      if (answerOk) {
        increaseNumberInMap(keysNumberCorrectlyAnsweredInSequence, key);
        checkLearnSuccess(key);
      } else {
        increaseNumberInMap(wrongAnswered, key);
        resetNumberCorrectAnsweredInSequence(key);
      }
    }
  }

  void increaseNumberInMap(Map<String, int> map, String key) {
    map[key] = (map[key] ?? 0) + 1;
  }

  void resetNumberCorrectAnsweredInSequence(String questKey) {
    if (keysNumberCorrectlyAnsweredInSequence.containsKey(questKey)) {
      keysNumberCorrectlyAnsweredInSequence[questKey] = 0;
    }
  }

  void checkLearnSuccess(String learnedAssociationKey) {
    int numberOfCorrectAnswersInSequence = keysNumberCorrectlyAnsweredInSequence[learnedAssociationKey] as int;
    if (runtime.appConfigData.getNumberOfCorrectAnswersToJudgeLearned() == numberOfCorrectAnswersInSequence) {
      markLearned(learnedAssociationKey, questData.directionReversed);
    }
  }

  /// Learned in the given direction, saved at once (recent errors are learned for this session only).
  /// The association leaves the quests when all directions are learned, otherwise (mixed) it goes on in the other one.
  void markLearned(String key, bool reversed) {
    learnedAssociationKeysThisSession.add(key);
    (reversed ? learnedBackwardsThisSession : learnedForwardsThisSession).add(key);
    if (! recentErrorsMode) {
      AssTraErrorReporter.inBackground(runtime.saveAssociationsLearned(questData.knowledgeFieldId, reversed, key));
    }
    keysNumberCorrectlyAnsweredInSequence.remove(key);
    var knowledgeFieldId = questData.knowledgeFieldId;
    if (isLearnedInAllDirections(knowledgeFieldId, key)) {
      keysNumberCorrectlyAnsweredDirection.putIfAbsent(key, () => reversed);
      keyValueActiveSubgroup.remove(key);
      keyValuePassiveSubgroup.remove(key); // learning backwards: shares its value with the asked key
    } else {
      keysNumberCorrectlyAnsweredDirection[key] = chooseDirectionToLearn(knowledgeFieldId, key);
    }
  }

}
