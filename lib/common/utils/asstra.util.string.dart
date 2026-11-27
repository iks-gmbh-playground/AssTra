import 'package:flutter/material.dart';

class AssTraStringUtil {

  /// alphabetical order, upper and lower case letters are equal
  static int abcCompare(String a, String b) {
    return a.toLowerCase().compareTo(b.toLowerCase());
  }

  static Text markdownStringToSizedText16(String text) {
    List<InlineSpan> textSpans = toMarkdownLineSpans(text, 16);
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[...textSpans],
      ),
    );
  }

  static Text markdownStringToSizedText18(String text) {
    List<InlineSpan> textSpans = toMarkdownLineSpans(text, 18);
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[...textSpans],
      ),
    );
  }

  static Text markdownStringToSizedText20(String text) {
    List<InlineSpan> textSpans = toMarkdownLineSpans(text, 20);
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[...textSpans],
      ),
    );
  }

  static Text markdownStringToSizedText22(String text) {
    List<InlineSpan> textSpans = toMarkdownLineSpans(text, 22);
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[...textSpans],
      ),
    );
  }


  static List<InlineSpan> toMarkdownLineSpans(String text, double fontSize) {
    final List<InlineSpan> textSpans = List.empty(growable: true);
    var boldStyle = TextStyle(fontWeight: FontWeight.bold, fontSize: fontSize);
    var normalStyle = TextStyle(fontWeight: FontWeight.normal, fontSize: fontSize);

    while(text.contains("*")) {
      var pos = text.indexOf('*');
      final firstPart = text.substring(0, pos);
      var secondPart = text.substring(pos+1);
      var thirdPart = '';
      pos = secondPart.indexOf('*');
      if (pos == -1) {
        text = '';
      } else {
        thirdPart = secondPart.substring(pos+1);
        secondPart = secondPart.substring(0, pos);
      }

      if (firstPart.isNotEmpty) {
        textSpans.add(TextSpan(text: firstPart, style: normalStyle));
      }
      textSpans.add(TextSpan(text: secondPart, style: boldStyle));

      text = thirdPart;
    }

    if (text.isNotEmpty) {
      textSpans.add(TextSpan(text: text, style: normalStyle));
    }

    return textSpans;

  }


  /// **bold** and *italic*: a star pair around text which does not start or end with a space. A star without its partner
  /// is a plain character.
  static final RegExp _answerMarkup = RegExp(r'\*\*(?=\S)(.+?)(?<=\S)\*\*|\*(?=\S)(.+?)(?<=\S)\*');

  /// The spans of an answer text, without a font size: the text style of the widget decides it.
  static List<InlineSpan> toAnswerSpans(String text) {
    final List<InlineSpan> textSpans = List.empty(growable: true);
    var end = 0;
    for (final match in _answerMarkup.allMatches(text)) {
      if (match.start > end) textSpans.add(TextSpan(text: text.substring(end, match.start)));
      final bold = match.group(1) != null;
      textSpans.add(TextSpan(text: bold ? match.group(1) : match.group(2),
          style: bold ? const TextStyle(fontWeight: FontWeight.bold) : const TextStyle(fontStyle: FontStyle.italic)));
      end = match.end;
    }
    if (end < text.length) textSpans.add(TextSpan(text: text.substring(end)));
    return textSpans;
  }


  /// Levenshtein distance (number of single character edits), ignoring upper/lower case.
  static int levenshteinDistance(String a, String b) {
    a = a.toLowerCase();
    b = b.toLowerCase();
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    List<int> previous = List.generate(b.length + 1, (j) => j);
    List<int> current = List.filled(b.length + 1, 0);
    for (int i = 1; i <= a.length; i++) {
      current[0] = i;
      for (int j = 1; j <= b.length; j++) {
        int substitutionCost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        current[j] = [previous[j] + 1, current[j - 1] + 1, previous[j - 1] + substitutionCost].reduce((x, y) => x < y ? x : y);
      }
      var swap = previous;
      previous = current;
      current = swap;
    }
    return previous[b.length];
  }

  /// The candidate most similar to [target] without being identical (ignoring upper/lower case), null if there is none.
  /// On a tie the first of the candidates wins.
  static String? findMostSimilar(String target, List<String> candidates) {
    String? mostSimilar;
    int smallestDistance = -1;
    for (var candidate in candidates) {
      int distance = levenshteinDistance(target, candidate);
      if (distance == 0) continue;
      if (smallestDistance == -1 || distance < smallestDistance) {
        smallestDistance = distance;
        mostSimilar = candidate;
      }
    }
    return mostSimilar;
  }


  static String millisToDurationString(int millis) {
    int hourCounter = millis ~/ (1000 * 60 * 60);
    millis %= 1000 * 60 * 60;
    int minuteCounter = millis ~/ (1000 * 60);
    millis %= 1000 * 60;
    int secondsCounter = millis ~/ 1000;
    millis %= 1000;

    if (hourCounter == 0 && minuteCounter == 0 && secondsCounter == 0) {
      return '$millis millis';
    } else if (hourCounter == 0 && minuteCounter == 0) {
      // 5050 ms -> '5,05 secs': the milliseconds are the decimals, without trailing zeros
      String decimals = millis.toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '');
      return decimals.isEmpty ? '$secondsCounter secs' : '$secondsCounter,$decimals secs';
    } else if (hourCounter == 0) {
      return '$minuteCounter min, $secondsCounter.${millis ~/ 100} secs';
    } else {
      return '$hourCounter h, $minuteCounter min, $secondsCounter secs';
    }

  }

  /// 90 -> '1m 30s', 120 -> '2m', 30 -> '30s'
  static String secondsToShortString(int totalSeconds) {
    int minutes = totalSeconds ~/ 60;
    int seconds = totalSeconds % 60;
    if (minutes == 0) return '${seconds}s';
    if (seconds == 0) return '${minutes}m';
    return '${minutes}m ${seconds}s';
  }

  static String durationToString(Duration duration) {
    String seconds = duration.inSeconds.remainder(60).toString();
    if (seconds.length == 1) seconds = '0$seconds';
    return '${duration.inMinutes}:$seconds';
  }

  static String createTimestampAsString() {
    var now = DateTime.now();
    String twoDigits(int number) => number.toString().padLeft(2, '0');
    return '${twoDigits(now.day)}-${twoDigits(now.month)}-${now.year} ${twoDigits(now.hour)}:${twoDigits(now.minute)}';
  }

  /// 1 -> '1st', 2 -> '2nd', 3 -> '3rd', 4 -> '4th', 11 -> '11th', 21 -> '21st'
  static String ordinal(int number) {
    int lastTwoDigits = number % 100;
    String suffix = 'th';
    if (lastTwoDigits < 11 || lastTwoDigits > 13) {
      suffix = switch (number % 10) { 1 => 'st', 2 => 'nd', 3 => 'rd', _ => 'th' };
    }
    return '$number$suffix';
  }


  static String mapOfPropertiesToString(Map<String,String> map, String innerPropSeparator, String outerPropSeparator) {
    if (innerPropSeparator == outerPropSeparator) throw Exception("Illegal Arguments: separators must differ");
    return map.entries.map((entry) => '${entry.key}$innerPropSeparator${entry.value}').join(outerPropSeparator);
  }

  static Map<String,String> stringToMapOfProperties(String mapAsString, String innerPropSeparator, String outerPropSeparator) {
    if (innerPropSeparator == outerPropSeparator) throw Exception("Illegal Arguments: separators must differ");
    Map<String,String> toReturn = {};
    var outerSplitResult = mapAsString.split(outerPropSeparator);
    for (var keyValuePair in outerSplitResult) {
      var innerSplitResult = keyValuePair.split(innerPropSeparator);
      String key = innerSplitResult.elementAt(0);
      String value = innerSplitResult.elementAt(1);
      toReturn.addEntries({key:value}.entries);
    }
    return toReturn;
  }

  static List<String> stringToList(String s, String separator) {
    if (s.isEmpty) return List.empty();
    if (separator == '\n') {
      s = s.replaceAll("\r", "");
    }
    return s.split(separator);
  }

  static String listToString(List<String> list, String separator) {
    return list.join(separator);
  }


  static Map<String,List<String>> stringToMapWithStringList(String mapAsString, String innerPropSeparator, String outerPropSeparator, String listSeparator) {
    if (mapAsString.isEmpty) return {};
    if (innerPropSeparator == outerPropSeparator ||
    innerPropSeparator == listSeparator ||
    outerPropSeparator == listSeparator
    ) {
      throw Exception("Illegal Arguments: separators must differ");
    }

    Map<String,List<String>> toReturn = {};
    var outerSplitResult = mapAsString.split(outerPropSeparator);
    for (var keyValuePair in outerSplitResult) {
      var innerSplitResult = keyValuePair.split(innerPropSeparator);
      String key = innerSplitResult.elementAt(0);
      String listAsString = innerSplitResult.elementAt(1);
      List<String> value = stringToList(listAsString, listSeparator);
      toReturn.addEntries({key:value}.entries);
    }
    return toReturn;
  }

  static String mapWithStringListToString(Map<String,List<String>> map, String innerPropSeparator, String outerPropSeparator, String listSeparator) {
    if (innerPropSeparator == outerPropSeparator ||
        innerPropSeparator == listSeparator ||
        outerPropSeparator == listSeparator
    ) {
      throw Exception("Illegal Arguments: separators must differ");
    }

    String toReturn = "";
    map.forEach((key, listValue) {
      String value = listToString(listValue, listSeparator);
      toReturn += '$key$innerPropSeparator$value$outerPropSeparator';
    });

    if (toReturn.isEmpty) return toReturn;
    return toReturn.substring(0, toReturn.length-outerPropSeparator.length);
  }

}