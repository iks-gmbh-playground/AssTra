import 'package:asstra/common/do.dart';

import '../common/asstra.constants.dart';

class EndlessQuizProperties extends PersistentProperties {

  static const String lastTotalScore = 'lastTotalScore';
  static const String lastSeriesScore = 'lastSeriesScore';
  static const String lastQuestTimestamp = 'lastQuestTimestamp';

  EndlessQuizProperties.fromString(String instanceAsString) {
    addFromStringToMap(instanceAsString, propertySeparator, properties);
  }

  int getLastTotalScore() {
    return getIntValue(lastTotalScore, 0);
  }

  int getLastSeriesScore() {
    return getIntValue(lastSeriesScore, 0);
  }

  /// milliseconds since epoch of the last answered quest, now if there was none yet
  int getLastQuestTimestamp() {
    return getIntValue(lastQuestTimestamp, DateTime.now().millisecondsSinceEpoch);
  }

  void setLastTotalScore(int value) {
    addProperty(lastTotalScore, value.toString());
  }

  void setLastSeriesScore(int value) {
    addProperty(lastSeriesScore, value.toString());
  }

  void setLastQuestTimestamp(int value) {
    addProperty(lastQuestTimestamp, value.toString());
  }

}

/// The rules of the endless quiz: how an answer changes the scores and when a series is too old to be continued.
class EndlessQuiz {

  static const int obsoleteLimitInMillis = 1000 * 60 * 30;  // half an hour
  static const int limitBonusMalus = 5;

  /// applies the answer to the scores and remembers when it was given ([nowMillis]: milliseconds since epoch)
  static EndlessQuizProperties updatedEndlessQuizData(EndlessQuizProperties quizData, bool answerOk, {int? nowMillis}) {
    checkSeriesScore(quizData, answerOk);
    checkTotalScore(quizData);
    checkBonusMalus(quizData, limitBonusMalus);
    quizData.setLastQuestTimestamp(nowMillis ?? DateTime.now().millisecondsSinceEpoch);
    return quizData;
  }

  static void checkSeriesScore(EndlessQuizProperties quizData, bool answerOk) {
    if (answerOk) {
      if (quizData.getLastSeriesScore() < 0) {
        quizData.setLastSeriesScore(0); // reset
      } else {
        quizData.setLastSeriesScore(quizData.getLastSeriesScore() + 1);
      }
    } else {
      if (quizData.getLastSeriesScore() > 0) {
        quizData.setLastSeriesScore(0); // reset
      } else {
        quizData.setLastSeriesScore(quizData.getLastSeriesScore() - 1);
      }
    }
  }

  static void checkTotalScore(EndlessQuizProperties quizData) {
    if (quizData.getLastSeriesScore() > 0) {
      quizData.setLastTotalScore(quizData.getLastTotalScore() + 1);
    }
    if (quizData.getLastSeriesScore() < 0) {
      quizData.setLastTotalScore(quizData.getLastTotalScore() - 1);
    }
  }

  static void checkBonusMalus(EndlessQuizProperties quizData, int bonusLimit) {
    int score = quizData.getLastSeriesScore();
    while (score > 0 && score >= bonusLimit) {
      quizData.setLastTotalScore(quizData.getLastTotalScore() + 1);
      score = score - bonusLimit;
    }

    score = quizData.getLastSeriesScore();
    while (score < 0 && score <= -bonusLimit) {
      quizData.setLastTotalScore(quizData.getLastTotalScore() - 1);
      score = score + bonusLimit;
    }
  }

  /// A series which was not continued for [obsoleteLimitInMillis] starts again at 0, the total score stays.
  /// Returns whether the series was reset.
  static bool resetSeriesIfObsolete(EndlessQuizProperties quizData, {int? nowMillis}) {
    var now = nowMillis ?? DateTime.now().millisecondsSinceEpoch;
    if (now - quizData.getLastQuestTimestamp() <= obsoleteLimitInMillis) return false;
    quizData.setLastQuestTimestamp(now);
    quizData.setLastSeriesScore(0);
    return true;
  }

}
