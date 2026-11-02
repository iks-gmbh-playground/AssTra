import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';

import '../2.manage.knowledge.base/do.manage.knowledge.base.dart';
import '../do.main.dart';

class QuestData {
  final String knowledgeFieldId;
  final String question;
  final String questKey;
  final List<String> possibleAnswers = List.empty(growable: true);
  final String correctAnswer;
  final bool directionReversed;
  /// forward keys of the associations the answer counts for: the asked association,
  /// learning backwards all associations sharing the asked value
  final List<String> associationKeys = List.empty(growable: true);
  /// all answers that are correct, backwards several keys may share the asked value
  final List<String> correctAnswers = List.empty(growable: true);
  String? actualAnswer;

  QuestData(this.knowledgeFieldId, this.question, this.questKey,
            List<String> possibleAnswers, this.correctAnswer,
            this.directionReversed, {List<String>? associationKeys, List<String>? correctAnswers})
  {
    this.possibleAnswers.addAll(possibleAnswers);
    this.associationKeys.addAll(associationKeys ?? [directionReversed ? correctAnswer : questKey]);
    this.correctAnswers.addAll(correctAnswers ?? [correctAnswer]);
  }

  @override
  String toString() {
    return 'QuestData{knowledgeFieldId: $knowledgeFieldId, question: $question, questKey: $questKey, possibleAnswers: $possibleAnswers, correctAnswer: $correctAnswer, directionReversed: $directionReversed, associationKeys: $associationKeys, correctAnswers: $correctAnswers, actualAnswer: $actualAnswer}';
  }
}

/// An association answered wrong in one direction, always listed in forward orientation (key and value as in the knowledge field).
class WrongAssociation {
  final String knowledgeFieldId;
  final String key;
  final String value;
  /// asked backwards: the value was asked and the key was the answer
  final bool reversed;

  WrongAssociation(this.knowledgeFieldId, this.key, this.value, {this.reversed = false});

  RecentErrorId get id => (key: key, reversed: reversed);

  @override
  String toString() {
    return 'WrongAssociation{knowledgeFieldId: $knowledgeFieldId, key: $key, value: $value, reversed: $reversed}';
  }
}

class ExecResult {
  final ExecConfig execConfig;
  final List<KnowledgeField> knowledgeFields;
  final int durationInMillis;
  final int questsDone;
  final int questsOk;
  final int associationsTotal;
  final int associationsLearned;
  final List<WrongAssociation> wrongAssociations;
  /// the knowledge fields are reduced to the recent errors (no hall of fame)
  final bool recentErrorsMode;
  /// recent errors whose last quest in this execution was answered correctly
  final List<WrongAssociation> removableRecentErrors;

  ExecResult(this.execConfig, this.knowledgeFields, this.durationInMillis,
      this.questsDone, this.questsOk,
      this.associationsTotal, this.associationsLearned,
      {this.wrongAssociations = const [], this.recentErrorsMode = false, this.removableRecentErrors = const []});

  ExecResult.empty() :
        execConfig = const MatchConfig(DirectionMode.forwards, 0),
        knowledgeFields = List.empty(),
        durationInMillis = 0,
        questsDone = 0,
        questsOk = 0,
        associationsTotal = 0,
        associationsLearned = 0,
        wrongAssociations = const [],
        recentErrorsMode = false,
        removableRecentErrors = const [];

  @override
  String toString() {
    var list = knowledgeFields.map((e) => e.getName()).toList();
    return 'ExecResult{execConfig: $execConfig, knowledgeFields: ${AssTraStringUtil.listToString(list, ", ")}, duration: $durationInMillis, questsDone: $questsDone, questsOk: $questsOk, associationsTotal: $associationsTotal, associationsLearned: $associationsLearned}';
  }
}

/// What is executed. Each kind of execution has its own class: what only one kind has is typed, no casts are needed.
sealed class ExecConfig {
  final DirectionMode directionMode;
  const ExecConfig(this.directionMode);

  StartMode get startMode;
}

/// Training: each association is asked until it is learned.
final class TrainingConfig extends ExecConfig {
  final TrainingMode trainingMode;
  const TrainingConfig(super.directionMode, this.trainingMode);

  @override
  StartMode get startMode => StartMode.training;
}

/// Behaves like training, but the answer is revealed and rated by the user instead of picked from buttons.
final class LearningConfig extends ExecConfig {
  final TrainingMode trainingMode;
  const LearningConfig(super.directionMode, this.trainingMode);

  @override
  StartMode get startMode => StartMode.learning;
}

/// A game: the quests are played, the learned state is neither used nor changed.
sealed class PlayingConfig extends ExecConfig {
  const PlayingConfig(super.directionMode);

  @override
  StartMode get startMode => StartMode.playing;

  PlayingMode get playingMode;
}

/// Match: a fixed number of quests.
final class MatchConfig extends PlayingConfig {
  final int quests;
  const MatchConfig(super.directionMode, this.quests);

  @override
  PlayingMode get playingMode => PlayingMode.match;
}

/// Race: as many quests as possible in the given time.
final class RaceConfig extends PlayingConfig {
  final int seconds;
  const RaceConfig(super.directionMode, this.seconds);

  @override
  PlayingMode get playingMode => PlayingMode.race;
}

/// Endless quiz: all knowledge fields, no end; only its score is kept.
final class EndlessQuizConfig extends PlayingConfig {
  const EndlessQuizConfig(super.directionMode);

  @override
  PlayingMode get playingMode => PlayingMode.endlessQuiz;
}

