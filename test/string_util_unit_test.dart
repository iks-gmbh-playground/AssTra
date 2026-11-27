import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';


void main() {

  test('listToString', () {
    List<String> list = List.empty(growable: true);
    list.add("A");
    list.add("B");
    String result = AssTraStringUtil.listToString(list, "__");
    expect(result, "A__B");
  });

  test('stringToList', () {
    String stringAsList = "A__B__C";
    List<String> result = AssTraStringUtil.stringToList(stringAsList, "__");
    expect(result.elementAt(0), "A");
    expect(result.elementAt(1), "B");
    expect(result.elementAt(2), "C");
    expect(result.length, 3);
  });

  test('mapOfPropertiesToString', () {
    Map<String,String> map = {};
    map.addEntries({'key1':'value1'}.entries);
    map.addEntries({'key2':'value2'}.entries);
    String result = AssTraStringUtil.mapOfPropertiesToString(map, "-", "|");
    expect(result, "key1-value1|key2-value2");
  });

  test('stringToMapOfProperties', () {
    String mapAsString = "key1--value1||key2--value2";
    Map<String,String> result = AssTraStringUtil.stringToMapOfProperties(mapAsString, "--", "||");
    expect(result['key1'], "value1");
    expect(result['key2'], "value2");
    expect(result.length, 2);
  });

  test('mapWithStringListToString', () {
    Map<String,List<String>> map = {};
    List<String> list1 = {'a','b'}.toList();
    map.addEntries({'key1':list1}.entries);
    List<String> list2 = {'1','2','3'}.toList();
    map.addEntries({'key2':list2}.entries);
    String result = AssTraStringUtil.mapWithStringListToString(map, "-", "#", ',');
    expect(result, "key1-a,b#key2-1,2,3");
  });

  test('stringToMapWithStringList', () {
    String mapAsString = "key1--v1,v2,v3||key2--v4,v5";
    Map<String,List<String>> result = AssTraStringUtil.stringToMapWithStringList(mapAsString, "--", "||", ",");
    expect(result['key1']?.elementAt(2), "v3");
    expect(result['key1']?.length, 3);
    expect(result['key2']?.elementAt(0), "v4");
    expect(result['key2']?.length, 2);
    expect(result.length, 2);
  });

  test('Nothing to format', () {
    const text = 'xy';
    List<InlineSpan> result = AssTraStringUtil.toMarkdownLineSpans(text, 12);
    expect(result.length, 1);
  });

  test('One bold part to format', () {
    const text = 'xy *bold* bla';
    List<InlineSpan> result = AssTraStringUtil.toMarkdownLineSpans(text, 12);
    expect(result.length, 3);
  });

  test('One bold part to format without end tag', () {
    const text = 'xy *bold bla';
    List<InlineSpan> result = AssTraStringUtil.toMarkdownLineSpans(text, 12);
    expect(result.length, 2);
  });

  test('Three bold part to format', () {
    const text = 'start *bold1* bla *bold2* bla *bold3* end';
    List<InlineSpan> result = AssTraStringUtil.toMarkdownLineSpans(text, 12);
    expect(result.length, 7);
  });


  /// the text and the (bold, italic) style of each span
  List<(String?, bool, bool)> answerParts(String text) => [
    for (var span in AssTraStringUtil.toAnswerSpans(text).cast<TextSpan>())
      (span.text, span.style?.fontWeight == FontWeight.bold, span.style?.fontStyle == FontStyle.italic),
  ];

  test('answer: a star pair is italic, a double star pair is bold, the stars are no text', () {
    expect(answerParts('gehen, *laufen*, **rennen**'), [
      ('gehen, ', false, false), ('laufen', false, true), (', ', false, false), ('rennen', true, false),
    ]);
  });

  test('answer: stars without a partner or next to a space are plain characters', () {
    expect(answerParts('2 * 3 * 4'), [('2 * 3 * 4', false, false)]);
    expect(answerParts('*open'), [('*open', false, false)]);
    expect(answerParts('a ** b'), [('a ** b', false, false)]);
    expect(answerParts('plain'), [('plain', false, false)]);
    expect(AssTraStringUtil.toAnswerSpans(''), isEmpty);
  });

  test('levenshteinDistance', () {
    expect(AssTraStringUtil.levenshteinDistance('kitten', 'sitting'), 3);
    expect(AssTraStringUtil.levenshteinDistance('abc', 'abc'), 0);
    expect(AssTraStringUtil.levenshteinDistance('Paris', 'paris'), 0);
    expect(AssTraStringUtil.levenshteinDistance('', 'abc'), 3);
    expect(AssTraStringUtil.levenshteinDistance('abc', ''), 3);
    expect(AssTraStringUtil.levenshteinDistance('', ''), 0);
  });

  test('findMostSimilar picks the nearest candidate', () {
    expect(AssTraStringUtil.findMostSimilar('Rome', ['Berlin', 'Roma', 'Paris']), 'Roma');
  });

  test('findMostSimilar skips identical candidates', () {
    expect(AssTraStringUtil.findMostSimilar('Rome', ['Rome', 'rome', 'Roma', 'Paris']), 'Roma');
  });

  test('findMostSimilar returns null without a different candidate', () {
    expect(AssTraStringUtil.findMostSimilar('Rome', []), isNull);
    expect(AssTraStringUtil.findMostSimilar('Rome', ['Rome', 'ROME']), isNull);
  });

  test('findMostSimilar takes the first candidate on a tie', () {
    expect(AssTraStringUtil.findMostSimilar('abc', ['abd', 'abe']), 'abd');
    expect(AssTraStringUtil.findMostSimilar('abc', ['abe', 'abd']), 'abe');
  });

  test('format millis to duration string', () {
    expect(AssTraStringUtil.millisToDurationString(123), '123 millis');
    expect(AssTraStringUtil.millisToDurationString(1230), '1,23 secs');
    expect(AssTraStringUtil.millisToDurationString(5050), '5,05 secs');
    expect(AssTraStringUtil.millisToDurationString(5000), '5 secs');
    expect(AssTraStringUtil.millisToDurationString(1000), '1 secs');
    expect(AssTraStringUtil.millisToDurationString(60000), '1 min, 0.0 secs');
    expect(AssTraStringUtil.millisToDurationString(65432), '1 min, 5.4 secs');
    expect(AssTraStringUtil.millisToDurationString(59999), '59,999 secs');
    expect(AssTraStringUtil.millisToDurationString(1001), '1,001 secs');
    expect(AssTraStringUtil.millisToDurationString(1010), '1,01 secs');
    expect(AssTraStringUtil.millisToDurationString(1100), '1,1 secs');
    expect(AssTraStringUtil.millisToDurationString(119999), '1 min, 59.9 secs');
    expect(AssTraStringUtil.millisToDurationString(3600000), '1 h, 0 min, 0 secs');
    expect(AssTraStringUtil.millisToDurationString(9876542),
        '2 h, 44 min, 36 secs');
  });

  test('the timestamp has two digits for every part', () {
    expect(AssTraStringUtil.createTimestampAsString(), matches(RegExp(r'^\d{2}-\d{2}-\d{4} \d{2}:\d{2}$')));
  });

  test('ordinal numbers', () {
    expect([1, 2, 3, 4, 10, 11, 12, 13, 14, 21, 22, 23, 100, 101, 111, 112, 113].map(AssTraStringUtil.ordinal),
        ['1st', '2nd', '3rd', '4th', '10th', '11th', '12th', '13th', '14th', '21st', '22nd', '23rd', '100th', '101st', '111th', '112th', '113th']);
  });
}
