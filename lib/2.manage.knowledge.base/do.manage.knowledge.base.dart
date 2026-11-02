import 'dart:math';

import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/cupertino.dart';
import 'package:hive/hive.dart';

part 'do.manage.knowledge.base.g.dart';

@HiveType(typeId: 0)
class KnowledgeField {
  @HiveField(0)
  late final String knowledgeArea;
  @HiveField(1)
  late final String questionTemplateForward;
  @HiveField(2)
  late final String questionTemplateBackwards;
  @HiveField(3)
  late final String keyName;
  @HiveField(4)
  late final String valueName;
  @HiveField(5)
  late String type;
  @HiveField(6)
  final Map<String,String> keyValuePairs;
  /// What identifies the knowledge field: all persisted data refers to it (learned state, errors, hall of fame, usage order).
  /// The name is for display only, it may be equal for knowledge fields of different areas and is free to change.
  @HiveField(7)
  final String id;
  /// import only, not persisted: all lines of the import file, a key with several values and a value with several keys found in it
  final List<MapEntry<String,String>> importedPairs = [];
  String importFileName = '';
  /// import only: why nothing can be imported from the file (not readable, too large, wrong format), null if it was read
  String? importError;
  /// import only: the numbers of the lines of the file which are neither empty, nor a comment, nor an association
  final List<int> invalidLineNumbers = [];
  MapEntry<String, Set<String>>? ambiguousKeyExample;
  MapEntry<String, Set<String>>? ambiguousValueExample;

  /// [id]: of an existing knowledge field (persisted, or a copy of it), a new one gets a new id; knowledge fields saved
  /// before the ids were introduced have none, they get one which the migration saves;
  /// [keyValuePairs]: the associations of a persisted knowledge field (copied), the generated Hive adapter passes them
  KnowledgeField(this.knowledgeArea, this.keyName, this.valueName, this.type, this.questionTemplateForward, this.questionTemplateBackwards, {String? id, Map<String,String>? keyValuePairs})
      : id = id ?? newId(),
        keyValuePairs = {...?keyValuePairs};

  /// letters and digits only: the id is used inside persisted property strings and as a box key
  static String newId() {
    var random = Random.secure();
    String part() => random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0');
    return 'f${part()}${part()}';
  }

  KnowledgeField.empty() : id = newId(), keyValuePairs = {} {
    knowledgeArea = '';
    keyName = '';
    valueName = '';
    questionTemplateForward = '';
    questionTemplateBackwards = '';
    type = KnowledgeFieldType.oneWay.name;
  }

  /// the result of an import which failed: shows [message] instead of any data
  KnowledgeField.importFailed(String message) : id = newId(), keyValuePairs = {} {
    knowledgeArea = '';
    keyName = '';
    valueName = '';
    questionTemplateForward = '';
    questionTemplateBackwards = '';
    type = KnowledgeFieldType.oneWay.name;
    importError = message;
  }

  /// nothing was read from the import file and nothing went wrong either
  bool get isEmptyImport => keyValuePairs.isEmpty && importError == null && invalidLineNumbers.isEmpty;

  void addKeyValuePair(String key, String value) {
    keyValuePairs.addEntries({key:value}.entries);
  }

  /// an existing pair with the key is replaced: the new value counts
  void addKeyValuePairAsFirst(String key, String value) {
    Map<String,String> temp = Map.of(keyValuePairs);
    temp.remove(key);
    keyValuePairs.clear();
    keyValuePairs[key] = value;
    keyValuePairs.addAll(temp);
  }

  bool doesKeyExist(String key) {
    return keyValuePairs.containsKey(key);
  }

  /// how an association is displayed: only for display, a key is never recovered from it (it may contain hyphens itself)
  String associationAsString(String key) => "$key - ${keyValuePairs[key] ?? ''}";

  /// a byte order mark at the start of a file is no part of its first line
  static const String byteOrderMark = '﻿';

  KnowledgeField.formString(String s) : id = newId(), keyValuePairs = {} {
    if (s.startsWith(byteOrderMark)) s = s.substring(byteOrderMark.length);
    List<String> lines = AssTraStringUtil.stringToList(s, "\n");
    knowledgeArea = lines.elementAt(0).trim();
    List<String> splitResult = toKeyValuePair(lines.elementAt(1));
    keyName = splitResult.elementAt(0).trim();
    valueName = splitResult.elementAt(1).trim();
    questionTemplateForward = lines.elementAt(2).trim();
    questionTemplateBackwards = lines.elementAt(3).trim();

    const headerLines = 4;
    for (int i = headerLines; i < lines.length; i++) {
      String line = lines[i].trim();
      if (line.isEmpty || line.startsWith(propertySeparator)) continue; // empty lines and comments
      MapEntry<String,String>? pair = addAsKeyValuePair(line);
      if (pair == null) {
        invalidLineNumbers.add(i + 1);
      } else {
        importedPairs.add(pair);
      }
    }
    determineAmbiguities();
    type = determineDirectionType();
  }

  /// key and value, key name and value name as well as both questions swapped, based on all imported lines;
  /// header data changed in the import view replaces the imported one before swapping
  KnowledgeField reversed({String? area, String? keyName, String? valueName, String? questionForward, String? questionBackwards}) {
    questionForward ??= questionTemplateForward;
    questionBackwards ??= questionTemplateBackwards;
    KnowledgeField toReturn = KnowledgeField(area ?? knowledgeArea, valueName ?? this.valueName, keyName ?? this.keyName,
                                             directionTypeFor(questionForward), questionBackwards, questionForward);
    toReturn.importFileName = importFileName;
    for (var pair in importedPairs) {
      toReturn.addKeyValuePair(pair.value, pair.key);
      toReturn.importedPairs.add(MapEntry(pair.value, pair.key));
    }
    toReturn.determineAmbiguities();
    return toReturn;
  }

  // the map keeps only the last value of a key, so the ambiguities are collected from all imported lines
  void determineAmbiguities() {
    Map<String, Set<String>> valuesPerKey = {};
    Map<String, Set<String>> keysPerValue = {};
    for (var pair in importedPairs) {
      valuesPerKey.putIfAbsent(pair.key, () => {}).add(pair.value);
      keysPerValue.putIfAbsent(pair.value, () => {}).add(pair.key);
    }
    ambiguousKeyExample = firstAmbiguity(valuesPerKey);
    ambiguousValueExample = firstAmbiguity(keysPerValue);
  }

  static MapEntry<String, Set<String>>? firstAmbiguity(Map<String, Set<String>> map) {
    for (var entry in map.entries) {
      if (entry.value.length > 1) return entry;
    }
    return null;
  }

  /// an import file may be ambiguous in one direction only
  bool isAmbiguousInBothDirections() {
    return ambiguousKeyExample != null && ambiguousValueExample != null;
  }

  /// only the last value of each key would be imported, reversed the import is complete
  bool isAmbiguousInForwardDirectionOnly() {
    return ambiguousKeyExample != null && ambiguousValueExample == null;
  }

  String getForwardQuestion(String associationKey) {
    associationKey = checkForBoldFormat(associationKey);
    String template = questionTemplateForward;
    if (questionTemplateForward.isEmpty) {
      template = defaultTextQuestionInQuest;
    }
    return template.replaceAll('<>', associationKey);
  }

  String getBackwardQuestion(String associationValue) {
    associationValue = checkForBoldFormat(associationValue);
    String template = questionTemplateBackwards;
    if (questionTemplateBackwards.isEmpty) {
      template = defaultTextQuestionInQuest;
    }
    return template.replaceAll('<>', associationValue);
  }

  String checkForBoldFormat(String s) {
    if (! s.startsWith("*")) s = "*$s";
    if (! s.endsWith("*")) s = "$s*";
    return s;
  }

  void put(String key, String value) {
    keyValuePairs.addEntries({key:value}.entries);
  }

  /// for display, see [id]
  String getName() {
    return '$keyName - $valueName';
  }

  /// the same knowledge field by content: area and names, an import of it replaces the one already known
  bool hasSameNameAs(KnowledgeField other) {
    return knowledgeArea == other.knowledgeArea && keyName == other.keyName && valueName == other.valueName;
  }

  /// the type is saved by its name; a field is two way if it has a backward question
  bool get isTwoWay => type == KnowledgeFieldType.twoWay.name;
  bool get isOneWay => ! isTwoWay;

  IconData getIcon() {
    if (isTwoWay) {
      return twoWayArrow;
    }
    return oneWayArrow;
  }

  /// the directions asked for the chosen [mode]: both for mixed, a one way field has forwards only
  /// (false: forwards, true: backwards, as in the recent errors)
  List<bool> directionsFor(DirectionMode mode) {
    if (isOneWay) return const [false];
    return switch (mode) {
      DirectionMode.forwards => const [false],
      DirectionMode.backwards => const [true],
      DirectionMode.mixed => const [false, true],
    };
  }

  ValidationResult validate()
  {
    if (importError != null || invalidLineNumbers.isNotEmpty) {
      return ValidationResult.inputError;
    }

    if (isAmbiguousInBothDirections()) {
      return ValidationResult.ambiguousBothDirections;
    }

    if (! hasEnoughDistinctValues(getNumberOfDistinctValues())) {
      return ValidationResult.tooFewElements;
    }

    return ValidationResult.ok;
  }

  int getNumberOfDistinctValues() {
    return keyValuePairs.values.toSet().length;
  }

  // number of distinct values if key is deleted (newValue == null) or set to newValue
  int getNumberOfDistinctValuesAfterChange(String key, String? newValue) {
    Map<String,String> changed = Map.of(keyValuePairs);
    if (newValue == null) {
      changed.remove(key);
    } else {
      changed[key] = newValue;
    }
    return changed.values.toSet().length;
  }

  // number of distinct values if the pair of oldKey is replaced by newKey and newValue
  int getNumberOfDistinctValuesAfterReplace(String oldKey, String newKey, String newValue) {
    Map<String,String> changed = Map.of(keyValuePairs);
    changed.remove(oldKey);
    changed[newKey] = newValue;
    return changed.values.toSet().length;
  }

  // more distinct values than the minimal number of answers in a quest
  static bool hasEnoughDistinctValues(int numberOfDistinctValues) {
    return numberOfDistinctValues > minAnswersInQuestAllowed;
  }

  @override
  String toString() {
    final buffer = StringBuffer(knowledgeArea);
    buffer.write('\n');
    buffer.write('$keyName $propertySeparator $valueName');
    buffer.write('\n');
    buffer.write(questionTemplateForward);
    buffer.write('\n');
    buffer.write(questionTemplateBackwards);
    buffer.write('\n');
    keyValuePairs.forEach((key, value) { buffer.write('$key # $value');
    buffer.write('\n');});
    return buffer.toString();
  }

  /// returns the added pair, null if the line is no association: it needs exactly one separator, a key and a value
  MapEntry<String,String>? addAsKeyValuePair(String line) {
    List<String> splitResult = toKeyValuePair(line);
    if (splitResult.length != 2) return null;
    String key = splitResult.elementAt(0).trim();
    String value = splitResult.elementAt(1).trim();
    if (! isValidKeyOrValue(key) || ! isValidKeyOrValue(value)) return null;
    keyValuePairs.addEntries({key:value}.entries);
    return MapEntry(key, value);
  }

  List<String> toKeyValuePair(String line) => line.split(propertySeparator);

  /// a field without backward question is one-way, also ambiguous values allow both directions
  String determineDirectionType() {
    return directionTypeFor(questionTemplateBackwards);
  }

  static String directionTypeFor(String questionTemplateBackwards) {
    if (questionTemplateBackwards.trim().isEmpty) {
      return KnowledgeFieldType.oneWay.name;
    }
    return KnowledgeFieldType.twoWay.name;
  }

  /// the keys which start with [searchString]
  List<String> getKeyMatches(String searchString) {
    return keyValuePairs.keys.where((key) => key.startsWith(searchString)).toList();
  }

  /// the keys whose value starts with [searchString]
  List<String> getValueMatches(String searchString) {
    return keyValuePairs.entries.where((entry) => entry.value.startsWith(searchString)).map((entry) => entry.key).toList();
  }

  /// replaces the pair at its position, another pair with newKey is removed
  void replaceKeyValuePair(String oldKey, String newKey, String newValue) {
    Map<String,String> temp = Map.of(keyValuePairs);
    keyValuePairs.clear();
    for (var entry in temp.entries) {
      if (entry.key == oldKey) {
        keyValuePairs[newKey] = newValue;
      } else if (entry.key != newKey) {
        keyValuePairs[entry.key] = entry.value;
      }
    }
  }

  void deleteKeyValuePair(String key) {
    keyValuePairs.remove(key);
  }

  /// A key or value has to survive the export file: not empty, no separator of key and value, no line break.
  static bool isValidKeyOrValue(String text) {
    return text.trim().isNotEmpty && ! RegExp('[$propertySeparator\r\n]').hasMatch(text);
  }

}

class AssociationsLearned {
  static const String mapSeparator = "###";
  // for each knowledge field id the keys of the associations that are already learned
  Map<String, List<String>> forwardsLearned = {};
  Map<String, List<String>> backwardsLearned = {};

  AssociationsLearned();

  /// The format until data version 3, one string for all knowledge fields without any escaping: a key with one of
  /// its separators is lost or breaks the parsing. Only the migration reads it, see AssTraDbInit.migrate.
  AssociationsLearned.fromLegacyString(String s) {
    if (s.isEmpty) return;
    var splitResult = s.split(mapSeparator);
    forwardsLearned.addAll(AssTraStringUtil.stringToMapWithStringList(splitResult.elementAt(0), keyValueSeparator, propertySeparator, toListSeparator));
    backwardsLearned.addAll(AssTraStringUtil.stringToMapWithStringList(splitResult.elementAt(1), keyValueSeparator, propertySeparator, toListSeparator));
  }

  String toLegacyString() {
    return AssTraStringUtil.mapWithStringListToString(forwardsLearned, keyValueSeparator, propertySeparator, toListSeparator)
           + mapSeparator +
           AssTraStringUtil.mapWithStringListToString(backwardsLearned, keyValueSeparator, propertySeparator, toListSeparator);
  }

  /// what is saved for the knowledge field, null if nothing is learned in any direction
  Map<String, List<String>>? encode(String knowledgeFieldId) {
    var forwards = forwardsLearned[knowledgeFieldId] ?? const [];
    var backwards = backwardsLearned[knowledgeFieldId] ?? const [];
    if (forwards.isEmpty && backwards.isEmpty) return null;
    return {dbLearnedForwards: List.of(forwards), dbLearnedBackwards: List.of(backwards)};
  }

  /// [saved]: what [encode] returned, as it comes back from the database
  void decode(String knowledgeFieldId, dynamic saved) {
    if (saved is! Map) return;
    var forwards = [for (var key in saved[dbLearnedForwards] as List<dynamic>? ?? <dynamic>[]) key as String];
    var backwards = [for (var key in saved[dbLearnedBackwards] as List<dynamic>? ?? <dynamic>[]) key as String];
    if (forwards.isNotEmpty) forwardsLearned[knowledgeFieldId] = forwards;
    if (backwards.isNotEmpty) backwardsLearned[knowledgeFieldId] = backwards;
  }
}