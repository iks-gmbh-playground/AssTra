import 'package:asstra/common/utils/asstra.util.string.dart';

import 'asstra.constants.dart';

abstract class PersistentProperties {

  final Map<String, String> properties = {};

  @override
  String toString() {
    return AssTraStringUtil.mapOfPropertiesToString(properties, keyValueSeparator, propertySeparator);
  }

  void addProperty(String key, String value) {
    properties.addEntries({key:value}.entries);
  }

  /// A default is only returned, never stored: what was not set explicitly is not saved, so a changed default of a
  /// later version reaches the user.
  int getIntValue(String propName, int defaultValue) {
    return int.tryParse(properties[propName] ?? '') ?? defaultValue;
  }

  String getStringValue(String propName, String defaultValue) {
    return properties[propName] ?? defaultValue;
  }

  void addFromStringToMap(String inputString, String separator, Map<String,String> map) {
    if (separator == "=") throw Exception("Illegal Argument: $separator");
    var keyValueList = AssTraStringUtil.stringToList(inputString, separator);
    keyValueList.map((str) => str.split("="))
        .forEach((splitResult) => map.addEntries({splitResult.elementAt(0):splitResult.elementAt(1)}.entries));
  }

}