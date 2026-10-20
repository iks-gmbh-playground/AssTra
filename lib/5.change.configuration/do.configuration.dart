import '../common/asstra.constants.dart';
import '../common/do.dart';
import '../common/utils/asstra.util.string.dart';

class AssTraConfig extends PersistentProperties {
  static const String millisToWaitForNewQuest = 'millisToWaitForNewQuest';
  static const String numberOfCorrectAnswersToJudgeLearned = 'numberOfCorrectAnswersToJudgeLearned';
  static const String errorRateLimitForHighScores = 'errorRateLimitForHighScores';
  static const String numberOfAnswersInQuest = 'numberOfAnswersInQuest';

  AssTraConfig.fromString(String instanceAsString) {
    addFromStringToMap(instanceAsString, propertySeparator, properties);
  }

  int getNumberOfEntriesInHighscoreList() {
    return getIntValue('numberOfEntriesInHighscoreList', 10);
  }

  int getNumberOfAnswersInQuest() {
    return getIntValue(numberOfAnswersInQuest, 4).clamp(minAnswersInQuestAllowed, maxAnswersInQuestAllowed);
  }

  int getNumberOfSubgroupsForMuchKnowledge() {
    return getIntValue('numberOfSubgroupsForMuchKnowledge', 50);
  }

  int getNumberOfSubgroupsForSomeKnowledge() {
    return getIntValue('numberOfSubgroupsForSomeKnowledge', 25);
  }

  int getNumberOfSubgroupsForLittleKnowledge() {
    return getIntValue('numberOfSubgroupsForLittleKnowledge', 7);
  }

  int getMinListSizeToShowSearchField() {
    return getIntValue('minListSizeToShowSearchField', 5);
  }

  int getNumberOfCorrectAnswersToJudgeLearned() {
    return getIntValue(numberOfCorrectAnswersToJudgeLearned, 3);
  }

  int getMillisToWaitForNewQuest() {
    return getIntValue(millisToWaitForNewQuest, 1000);
  }

  int getErrorRateLimitForHighScores() {
    return getIntValue(errorRateLimitForHighScores, 0);
  }

  void setErrorRateLimitForHighScores(int value) {
    addProperty(errorRateLimitForHighScores, value.toString());
  }

  void setMillisToWaitForNewQuest(int value) {
    addProperty(millisToWaitForNewQuest, value.toString());
  }

  void setNumberOfCorrectAnswersToJudgeLearned(int value) {
    addProperty(numberOfCorrectAnswersToJudgeLearned, value.toString());
  }

  void setNumberOfAnswersInQuest(int value) {
    addProperty(numberOfAnswersInQuest, value.toString());
  }
}
