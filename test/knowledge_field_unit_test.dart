import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/do.main.dart';
import 'package:asstra/app.runtime.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:asstra/common/asstra.constants.dart';

void main() {
  createTestAppRuntimeData();

  test('validate two-way KnowledgeField', () {
    KnowledgeField testData1 = KnowledgeField('Area', 'Land', 'Hauptstadt', KnowledgeFieldType.twoWay.name, '', '');
    testData1.put('Schweden', 'Stockholm');
    testData1.put('Norwegen', 'Oslo');
    testData1.put('Finnland', 'Helinki');
    testData1.put('England', 'London');
    testData1.put('Island', 'Reykjavik');
    expect(ValidationResult.ok, testData1.validate());
  });

  test('searching and deleting work with the keys, hyphens in keys and values do not matter', () {
    KnowledgeField field = KnowledgeField('Area', 'Name', 'Value', KnowledgeFieldType.oneWay.name, '', '');
    field.put('Guinea', 'Conakry');
    field.put('Guinea-Bissau', 'Bissau');
    field.put('Jean-Paul', 'a - b');
    field.put('Jean', 'Paul - a - b');
    expect(field.getKeyMatches('Guinea'), ['Guinea', 'Guinea-Bissau']);
    expect(field.getValueMatches('Bis'), ['Guinea-Bissau']);
    expect(field.getValueMatches('Paul'), ['Jean']);
    expect(field.associationAsString('Jean-Paul'), 'Jean-Paul - a - b');

    field.deleteKeyValuePair('Guinea-Bissau');
    expect(field.keyValuePairs.keys, ['Guinea', 'Jean-Paul', 'Jean']);
    expect(field.keyValuePairs['Guinea'], 'Conakry');
  });

  test('adding a pair for an existing key replaces its value and puts it first', () {
    KnowledgeField field = KnowledgeField('Area', 'Name', 'Value', KnowledgeFieldType.oneWay.name, '', '');
    field.put('a', '1');
    field.put('b', '2');
    field.addKeyValuePairAsFirst('b', '20');
    expect(field.keyValuePairs.keys, ['b', 'a']);
    expect(field.keyValuePairs['b'], '20');
  });

  group('import file', () {
    const header = 'Area\nKey # Value\nQuestion <>\n\n';

    test('a byte order mark is not part of the area name', () {
      var field = KnowledgeField.formString('﻿${header}a # 1\nb # 2\nc # 3\n');
      expect(field.knowledgeArea, 'Area');
      expect(field.keyValuePairs, hasLength(3));
    });

    test('empty lines and comments are skipped, nothing else is dropped silently', () {
      var field = KnowledgeField.formString('${header}a # 1\n\n   \n# a comment\nb # 2\nc # 3\n');
      expect(field.keyValuePairs.keys, ['a', 'b', 'c']);
      expect(field.invalidLineNumbers, isEmpty);
      expect(field.validate(), ValidationResult.ok);
    });

    test('a line with several separators, an empty key or an empty value is invalid and named by its line number', () {
      var field = KnowledgeField.formString('${header}a # 1\nb # 2 # 3\nc # 3\n  # 4\nd # \ne # 5\n');
      expect(field.keyValuePairs.keys, ['a', 'c', 'e']);
      expect(field.invalidLineNumbers, [6, 9]); // "  # 4" is a comment
      expect(field.validate(), ValidationResult.inputError);
    });

    test('a failed import is no association and never ok', () {
      var field = KnowledgeField.importFailed('Cannot access file!');
      expect(field.importError, 'Cannot access file!');
      expect(field.isEmptyImport, isFalse);
      expect(field.validate(), ValidationResult.inputError);
      expect(KnowledgeField.empty().isEmptyImport, isTrue);
    });

    test('empty names with exactly one association do not break the validation', () {
      var field = KnowledgeField.formString('\n # \n\n\nonly # one\n');
      expect(field.validate(), ValidationResult.tooFewElements);
    });
  });

  test('defaults are returned, but never stored: they do not freeze in the saved configuration', () {
    var config = AssTraConfig.fromString('');
    expect(config.getNumberOfSubgroupsForMuchKnowledge(), 50);
    expect(config.getMillisToWaitForNewQuest(), 1000);
    expect(config.toString(), isEmpty);

    config.setMillisToWaitForNewQuest(500);
    expect(AssTraConfig.fromString(config.toString()).properties, {AssTraConfig.millisToWaitForNewQuest: '500'});
  });

  test('replacing a pair keeps its position and removes another pair with the new key', () {
    KnowledgeField field = KnowledgeField('Area', 'Name', 'Value', KnowledgeFieldType.oneWay.name, '', '');
    field.put('a', '1');
    field.put('b', '2');
    field.put('c', '3');
    field.replaceKeyValuePair('b', 'x', '20');
    expect(field.keyValuePairs.keys.toList(), ['a', 'x', 'c']);
    expect(field.keyValuePairs['x'], '20');
    field.replaceKeyValuePair('x', 'c', '30');
    expect(field.keyValuePairs.keys.toList(), ['a', 'c']);
    expect(field.keyValuePairs['c'], '30');
  });

  test('invalidate KnowledgeField due to size', () {
    KnowledgeField testData1 = KnowledgeField('Area', 'Land', 'Hauptstadt', KnowledgeFieldType.twoWay.name, '', '');
    testData1.put('Schweden', 'Stockholm');
    testData1.put('Norwegen', 'Oslo');
    expect(ValidationResult.tooFewElements, testData1.validate());
  });

  test('three distinct values are enough, independent of the configured number of answers', () {
    KnowledgeField testData1 = KnowledgeField('Area', 'Land', 'Hauptstadt', KnowledgeFieldType.twoWay.name, '', '');
    testData1.put('Schweden', 'Stockholm');
    testData1.put('Norwegen', 'Oslo');
    testData1.put('Finnland', 'Helinki');
    expect(ValidationResult.ok, testData1.validate());
  });

  test('invalidate one-way KnowledgeField with many associations but too few distinct values', () {
    KnowledgeField testData2 = KnowledgeField('Area', 'Land', 'Kontinent', KnowledgeFieldType.oneWay.name, '', '');
    testData2.put('China', 'Asien');
    testData2.put('Japan', 'Asien');
    testData2.put('Indien', 'Asien');
    testData2.put('Brasilien', 'Südamerika');
    testData2.put('Peru', 'Südamerika');
    expect(testData2.getNumberOfDistinctValues(), 2);
    expect(ValidationResult.tooFewElements, testData2.validate());
  });

  test('distinct values after deleting or overwriting an association', () {
    KnowledgeField testData2 = KnowledgeField('Area', 'Land', 'Kontinent', KnowledgeFieldType.oneWay.name, '', '');
    testData2.put('China', 'Asien');
    testData2.put('Japan', 'Asien');
    testData2.put('Brasilien', 'Südamerika');
    testData2.put('Island', 'Europa');
    expect(testData2.getNumberOfDistinctValues(), 3);
    expect(testData2.getNumberOfDistinctValuesAfterChange('China', null), 3); // Asien is still used by Japan
    expect(testData2.getNumberOfDistinctValuesAfterChange('Island', null), 2);
    expect(testData2.getNumberOfDistinctValuesAfterChange('Island', 'Asien'), 2);
    expect(testData2.getNumberOfDistinctValuesAfterChange('China', 'Ozeanien'), 4);
    expect(testData2.keyValuePairs.length, 4); // the field itself is unchanged
    expect(KnowledgeField.hasEnoughDistinctValues(2), isFalse);
    expect(KnowledgeField.hasEnoughDistinctValues(3), isTrue);
  });

  test('number of answers in quest is clamped to the allowed range', () {
    expect(AssTraConfig.fromString('numberOfAnswersInQuest=1').getNumberOfAnswersInQuest(), minAnswersInQuestAllowed);
    expect(AssTraConfig.fromString('numberOfAnswersInQuest=20').getNumberOfAnswersInQuest(), maxAnswersInQuestAllowed);
    expect(AssTraConfig.fromString('numberOfAnswersInQuest=abc').getNumberOfAnswersInQuest(), 4);
    expect(AssTraConfig.fromString('').getNumberOfAnswersInQuest(), 4);
    var config = AssTraConfig.fromString('');
    config.setNumberOfAnswersInQuest(7);
    expect(AssTraConfig.fromString(config.toString()).getNumberOfAnswersInQuest(), 7);
  });

  test('validate one-way KnowledgeField', () {
    KnowledgeField testData2 = KnowledgeField('Area', 'Land', 'Kontinent', KnowledgeFieldType.oneWay.name, '', '');
    testData2.put('China', 'Asien');
    testData2.put('Australien', 'Ozeanien');
    testData2.put('Brasilien', 'Südamerika');
    testData2.put('Peru', 'Südamerika');
    testData2.put('Mexiko', 'Nordamerika');
    testData2.put('Island', 'Europa');
    expect(ValidationResult.ok, testData2.validate());
  });

  test('validate two-way KnowledgeField with ambiguous values', () {
    KnowledgeField testData2 = KnowledgeField('Area', 'Land', 'Kontinent', KnowledgeFieldType.twoWay.name, '', '');
    testData2.put('China', 'Asien');
    testData2.put('Australien', 'Ozeanien');
    testData2.put('Brasilien', 'Südamerika');
    testData2.put('Peru', 'Südamerika');
    testData2.put('Mexiko', 'Nordamerika');
    testData2.put('Island', 'Europa');
    expect(ValidationResult.ok, testData2.validate());
  });

  test('the type of an imported KnowledgeField follows the backward question, ambiguous values do not matter', () {
    const header = 'Geography\nCountry # Continent\nOn which continent is <>?\n';
    const data = '\nBrasilien # Südamerika\nPeru # Südamerika\nIsland # Europa\nChina # Asien';
    expect(KnowledgeField.formString('${header}Name a country in <>!$data').type, KnowledgeFieldType.twoWay.name);
    expect(KnowledgeField.formString('$header$data').type, KnowledgeFieldType.oneWay.name);
    expect(KnowledgeField.formString('$header   $data').type, KnowledgeFieldType.oneWay.name);
  });

  test('an import file may be ambiguous in one direction only', () {
    const header = 'Geography\nCountry # Continent\nOn which continent is <>?\nName a country in <>!\n';
    const data = 'Brasilien # Südamerika\nIsland # Europa\nChina # Asien\nAustralien # Ozeanien\n';

    KnowledgeField sharedValue = KnowledgeField.formString('$header${data}Peru # Südamerika');
    expect(sharedValue.ambiguousKeyExample, isNull);
    expect(sharedValue.ambiguousValueExample!.key, 'Südamerika');
    expect(sharedValue.ambiguousValueExample!.value, {'Brasilien', 'Peru'});
    expect(sharedValue.validate(), ValidationResult.ok);

    KnowledgeField sharedKey = KnowledgeField.formString('$header${data}China # Antarktis');
    expect(sharedKey.ambiguousKeyExample!.key, 'China');
    expect(sharedKey.ambiguousKeyExample!.value, {'Asien', 'Antarktis'});
    expect(sharedKey.ambiguousValueExample, isNull);
    expect(sharedKey.validate(), ValidationResult.ok);

    // identical lines are no ambiguity
    expect(KnowledgeField.formString('$header${data}China # Asien').ambiguousKeyExample, isNull);

    KnowledgeField both = KnowledgeField.formString('$header${data}Peru # Südamerika\nChina # Antarktis');
    expect(both.isAmbiguousInBothDirections(), isTrue);
    expect(both.validate(), ValidationResult.ambiguousBothDirections);
  });

  test('a reversed import keeps all lines, also those with an ambiguous key', () {
    KnowledgeField original = KnowledgeField.formString('Geography\nContinent # Country\nName a country in <>!\nOn which continent is <>?\n'
        'Südamerika # Brasilien\nSüdamerika # Peru\nEuropa # Island\nAsien # China\nAsien # China');
    expect(original.isAmbiguousInForwardDirectionOnly(), isTrue);
    expect(original.keyValuePairs, hasLength(3)); // only the last value of a key

    KnowledgeField reversed = original.reversed();
    expect(reversed.knowledgeArea, 'Geography');
    expect(reversed.getName(), 'Country - Continent');
    expect(reversed.questionTemplateForward, 'On which continent is <>?');
    expect(reversed.questionTemplateBackwards, 'Name a country in <>!');
    expect(reversed.type, KnowledgeFieldType.twoWay.name);
    expect(reversed.keyValuePairs, {'Brasilien': 'Südamerika', 'Peru': 'Südamerika', 'Island': 'Europa', 'China': 'Asien'});
    expect(reversed.isAmbiguousInForwardDirectionOnly(), isFalse);
    expect(reversed.ambiguousValueExample!.key, 'Südamerika');
    expect(reversed.validate(), ValidationResult.ok);

    // changed header data is swapped instead of the imported one
    KnowledgeField reversedChanged = original.reversed(area: 'Geo', keyName: 'Kontinent', valueName: 'Land',
                                                       questionForward: '', questionBackwards: 'Wo liegt <>?');
    expect(reversedChanged.knowledgeArea, 'Geo');
    expect(reversedChanged.getName(), 'Land - Kontinent');
    expect(reversedChanged.questionTemplateForward, 'Wo liegt <>?');
    expect(reversedChanged.questionTemplateBackwards, '');
    expect(reversedChanged.type, KnowledgeFieldType.oneWay.name);
    expect(reversedChanged.keyValuePairs, hasLength(4));

    // without forward question the reversed field has no backward question
    expect(KnowledgeField.formString('Geography\nContinent # Country\n\nOn which continent is <>?\nAsien # China').reversed().type,
           KnowledgeFieldType.oneWay.name);
  });

  test('transform KnowledgeField to String', () {
    KnowledgeField knowledgeField = KnowledgeField('Area', 'Land', 'Kontinent', KnowledgeFieldType.twoWay.name, 'Q1?', 'Q2?');
    knowledgeField.put('China', 'Asien');
    knowledgeField.put('Australien', 'Ozeanien');
    String expected = '''Area
Land # Kontinent
Q1?
Q2?
China # Asien
Australien # Ozeanien
''';
    expect(knowledgeField.toString(), expected);
  });

  test('transform a string to KnowledgeField object', () {
    String importString = '''Geography
Country # Capital
What is the capital of <>?
In which country is <> the capital?
# a comment line
China # Asien
Australien # Ozeanien''';

    KnowledgeField knowledgeField = KnowledgeField.formString(importString);

    expect(knowledgeField.knowledgeArea, "Geography");
    expect(knowledgeField.getName(), "Country - Capital");
    expect(knowledgeField.getForwardQuestion("Norway"), "What is the capital of *Norway*?");
    expect(knowledgeField.getBackwardQuestion("Oslo"), "In which country is *Oslo* the capital?");
    expect(knowledgeField.keyValuePairs.length, 2);
    expect(knowledgeField.toString().trim().split("\n").length, 6);

  });


  group('export and import round trip', () {
    KnowledgeField roundTrip(KnowledgeField field) => KnowledgeField.formString(field.toString());

    test('a hyphen in the names of key and value survives', () {
      var field = KnowledgeField('Area', 'Country-Code', 'Name - Long', KnowledgeFieldType.twoWay.name, 'Q1?', 'Q2?');
      field.put('DE-AT', 'Germany-Austria');

      var imported = roundTrip(field);

      expect(imported.keyName, 'Country-Code');
      expect(imported.valueName, 'Name - Long');
      expect(imported.getName(), field.getName());
      expect(imported.keyValuePairs, {'DE-AT': 'Germany-Austria'});
    });

    test('everything of the knowledge field survives', () {
      var field = KnowledgeField('Area-1', 'Key', 'Value', KnowledgeFieldType.twoWay.name, 'What is <>?', 'Which key has <>?');
      field.put('1+1=2', 'true | false');
      field.put('a - b', 'c - d');

      var imported = roundTrip(field);

      expect(imported.knowledgeArea, 'Area-1');
      expect(imported.keyName, 'Key');
      expect(imported.questionTemplateForward, 'What is <>?');
      expect(imported.questionTemplateBackwards, 'Which key has <>?');
      expect(imported.keyValuePairs, field.keyValuePairs);
      expect(imported.toString(), field.toString());
    });
  });
}

void createTestAppRuntimeData() {
  appRuntimeData = AssTraRuntimeData(false,
      AssTraConfig.fromString('numberOfAnswersInQuest=4'),
      AppLastValueSetting.fromString(""),
      List.empty(),
      {},
      EndlessQuizProperties.fromString(""),
      AssociationsLearned());

}
