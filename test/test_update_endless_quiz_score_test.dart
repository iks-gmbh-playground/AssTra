import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:flutter_test/flutter_test.dart';


void main() {
  test('increase seriesScore and totalScore from 0', () {
    // arrange
    EndlessQuizProperties endlessQuizProperties = createTestEndlessQuizProperties(0,0);
    bool questOk = true;

    // act
    var result = EndlessQuiz.updatedEndlessQuizData(endlessQuizProperties, questOk);

    // assert
    expect(result.getLastSeriesScore(), 1);
    expect(result.getLastTotalScore(), 1);
  });

  test('decrease seriesScore and totalScore from 0', () {
    // arrange
    EndlessQuizProperties endlessQuizProperties = createTestEndlessQuizProperties(0,0);
    bool questOk = false;

    // act
    var result = EndlessQuiz.updatedEndlessQuizData(endlessQuizProperties, questOk);

    // assert
    expect(result.getLastSeriesScore(), -1);
    expect(result.getLastTotalScore(), -1);
  });

  test('increase totalScore without bonus from 0', () {
    // arrange
    EndlessQuizProperties endlessQuizProperties = createTestEndlessQuizProperties(1,0);
    bool questOk = true;

    // act 1
    var result1 = EndlessQuiz.updatedEndlessQuizData(endlessQuizProperties, questOk);

    // assert 1
    expect(result1.getLastSeriesScore(), 2);
    expect(result1.getLastTotalScore(), 1);

    // act 2
    result1 = EndlessQuiz.updatedEndlessQuizData(result1, questOk);
    var result2 = EndlessQuiz.updatedEndlessQuizData(result1, questOk);

    // assert
    expect(result2.getLastSeriesScore(), 4);
    expect(result2.getLastTotalScore(), 3);
  });

  test('decrease totalScore without bonus from 0', () {
    // arrange
    EndlessQuizProperties endlessQuizProperties = createTestEndlessQuizProperties(-1,0);
    bool questOk = false;

    // act 1
    var result1 = EndlessQuiz.updatedEndlessQuizData(endlessQuizProperties, questOk);

    // assert 1
    expect(result1.getLastSeriesScore(), -2);
    expect(result1.getLastTotalScore(), -1);

    // act 2
    result1 = EndlessQuiz.updatedEndlessQuizData(result1, questOk);
    var result2 = EndlessQuiz.updatedEndlessQuizData(result1, questOk);

    // assert 2
    expect(result2.getLastSeriesScore(), -4);
    expect(result2.getLastTotalScore(), -3);
  });

  test('increase seriesScore with bonus of 4', () {
    // arrange
    EndlessQuizProperties endlessQuizProperties = createTestEndlessQuizProperties(19,0);
    bool questOk = true;

    // act
    var result = EndlessQuiz.updatedEndlessQuizData(endlessQuizProperties, questOk);

    // assert
    expect(result.getLastSeriesScore(), 20);
    expect(result.getLastTotalScore(), 5);
  });

  test('decrease seriesScore with malus of 4', () {
    // arrange
    EndlessQuizProperties endlessQuizProperties = createTestEndlessQuizProperties(-19,0);
    bool questOk = false;

    // act
    var result = EndlessQuiz.updatedEndlessQuizData(endlessQuizProperties, questOk);

    // assert
    expect(result.getLastSeriesScore(), -20);
    expect(result.getLastTotalScore(), -5);
  });

  group('age of the series', () {
    const minute = 60 * 1000;
    final now = DateTime(2026, 10, 29, 12, 0, 0, 500).millisecondsSinceEpoch;

    EndlessQuizProperties quizAnsweredMinutesAgo(int minutes) {
      var quizData = createTestEndlessQuizProperties(7, 12);
      quizData.setLastQuestTimestamp(now - minutes * minute);
      return quizData;
    }

    test('a series not continued for more than half an hour starts again at 0, the total score stays', () {
      var quizData = quizAnsweredMinutesAgo(31);

      expect(EndlessQuiz.resetSeriesIfObsolete(quizData, nowMillis: now), isTrue);

      expect(quizData.getLastSeriesScore(), 0);
      expect(quizData.getLastTotalScore(), 12);
      expect(quizData.getLastQuestTimestamp(), now);
    });

    test('a series continued within half an hour is kept', () {
      var quizData = quizAnsweredMinutesAgo(29);

      expect(EndlessQuiz.resetSeriesIfObsolete(quizData, nowMillis: now), isFalse);

      expect(quizData.getLastSeriesScore(), 7);
      expect(quizData.getLastQuestTimestamp(), now - 29 * minute);
    });

    test('a quiz never played before has no obsolete series', () {
      var quizData = createTestEndlessQuizProperties(0, 0);

      expect(EndlessQuiz.resetSeriesIfObsolete(quizData), isFalse);
    });

    test('the timestamp is a time since epoch, not the millisecond within the second', () {
      expect(createTestEndlessQuizProperties(0, 0).getLastQuestTimestamp(), greaterThan(1000 * 1000 * 1000 * 1000));
    });

    test('an answer remembers when it was given', () {
      var quizData = quizAnsweredMinutesAgo(100);

      EndlessQuiz.updatedEndlessQuizData(quizData, true, nowMillis: now);

      expect(quizData.getLastQuestTimestamp(), now);
      expect(EndlessQuiz.resetSeriesIfObsolete(quizData, nowMillis: now + 10 * minute), isFalse);
    });
  });

}

EndlessQuizProperties createTestEndlessQuizProperties(int seriesScore, int totalScore) {
  String propString = EndlessQuizProperties.lastSeriesScore + "=" + seriesScore.toString()
                      + propertySeparator +
                      EndlessQuizProperties.lastTotalScore + "=" + totalScore.toString();
  return EndlessQuizProperties.fromString(propString);
}
