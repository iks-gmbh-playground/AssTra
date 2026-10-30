import 'dart:io';

import 'package:asstra/2.manage.knowledge.base/do.manage.knowledge.base.dart';
import 'package:asstra/3.endless.quiz/do.endlessquiz.dart';
import 'package:asstra/5.change.configuration/do.configuration.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/do.main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

late Directory hiveDir;

void main() {
  setUpAll(() {
    hiveDir = Directory.systemTemp.createTempSync('asstra_recent_errors_test');
    Hive.init(hiveDir.path);
  });

  tearDownAll(() {
    try { hiveDir.deleteSync(recursive: true); } catch (exception) { /* best effort only */ }
  });

  // the id of the knowledge field, other than its name 'Key - Value'
  const fieldId = 'fKeyValue';
  late AssTraRuntimeData runtimeData;

  setUp(() {
    var field = KnowledgeField('Area', 'Key', 'Value', KnowledgeFieldType.twoWay.name, '', '', id: fieldId);
    for (var i = 0; i < 4; i++) {
      field.addKeyValuePair('key $i', 'value $i');
    }
    runtimeData = AssTraRuntimeData(false, AssTraConfig.fromString(""), AppLastValueSetting.fromString(""), [field], {},
        EndlessQuizProperties.fromString(""), AssociationsLearned.fromString(""));
  });


  group('keys and directions', () {
    test('an error is added once per key and direction', () async {
      await runtimeData.addRecentError(fieldId, 'key 0', false);
      await runtimeData.addRecentError(fieldId, 'key 0', false);
      await runtimeData.addRecentError(fieldId, 'key 0', true);
      await runtimeData.addRecentError(fieldId, 'key 1', false);

      expect(runtimeData.getRecentErrors(fieldId), [(key: 'key 0', reversed: false), (key: 'key 0', reversed: true), (key: 'key 1', reversed: false)]);
      expect(runtimeData.getRecentErrorsTotal(), 3);
      expect(runtimeData.hasRecentError(fieldId, 'key 0', true), isTrue);
      expect(runtimeData.hasRecentError(fieldId, 'key 1', true), isFalse);
    });

    test('removing an error leaves the same key in the other direction', () async {
      await runtimeData.addRecentError(fieldId, 'key 0', false);
      await runtimeData.addRecentError(fieldId, 'key 0', true);
      await runtimeData.removeRecentErrorIds(fieldId, [(key: 'key 0', reversed: false)]);

      expect(runtimeData.recentErrors[fieldId], [(key: 'key 0', reversed: true)]);
      await runtimeData.removeRecentErrorIds(fieldId, [(key: 'key 0', reversed: true)]);
      expect(runtimeData.recentErrors, isEmpty);
    });

    test('the reduced knowledge field holds each key with a recent error once', () async {
      await runtimeData.addRecentError(fieldId, 'key 2', false);
      await runtimeData.addRecentError(fieldId, 'key 2', true);
      await runtimeData.addRecentError(fieldId, 'key 0', true);

      expect(runtimeData.createRecentErrorsField(fieldId).keyValuePairs.keys, ['key 2', 'key 0']);
    });

    test('errors of deleted keys are not counted', () async {
      await runtimeData.addRecentError(fieldId, 'key 0', false);
      await runtimeData.addRecentError(fieldId, 'gone', true);
      expect(runtimeData.getRecentErrors(fieldId), [(key: 'key 0', reversed: false)]);
    });
  });

  group('saved format', () {
    final errors = [(key: 'key 0', reversed: false), (key: 'key 1', reversed: true), (key: 'key 2', reversed: false), (key: 'key 0', reversed: true)];

    test('is saved per direction and read back as it was', () {
      var saved = AssTraRuntimeData.encodeRecentErrors(errors);
      expect(saved, {dbRecentErrorsForwards: ['key 0', 'key 2'], dbRecentErrorsBackwards: ['key 1', 'key 0']});
      expect(AssTraRuntimeData.decodeRecentErrors(saved, twoWay: true),
          [(key: 'key 0', reversed: false), (key: 'key 2', reversed: false), (key: 'key 1', reversed: true), (key: 'key 0', reversed: true)]);
    });

    test('keys which look like a direction stay what they are', () {
      var tricky = [(key: dbRecentErrorsBackwards, reversed: false), (key: dbRecentErrorsForwards, reversed: true)];
      expect(AssTraRuntimeData.decodeRecentErrors(AssTraRuntimeData.encodeRecentErrors(tricky), twoWay: true), unorderedEquals(tricky));
    });

    test('a plain list of keys saved earlier counts for both directions of a two way field', () {
      expect(AssTraRuntimeData.decodeRecentErrors(['key 0', 'key 1'], twoWay: true),
          [(key: 'key 0', reversed: false), (key: 'key 0', reversed: true), (key: 'key 1', reversed: false), (key: 'key 1', reversed: true)]);
    });

    test('a plain list of keys saved earlier counts forwards only for a one way field', () {
      expect(AssTraRuntimeData.decodeRecentErrors(['key 0', 'key 1'], twoWay: false),
          [(key: 'key 0', reversed: false), (key: 'key 1', reversed: false)]);
    });

    test('a saved direction without keys is empty', () {
      expect(AssTraRuntimeData.decodeRecentErrors({dbRecentErrorsForwards: ['key 0']}, twoWay: true), [(key: 'key 0', reversed: false)]);
    });

    test('survives Hive', () async {
      await runtimeData.addRecentError(fieldId, 'key 0', false);
      await runtimeData.addRecentError(fieldId, 'key 0', true);
      var box = await Hive.openBox(dbBoxNameRecentErrors);
      expect(AssTraRuntimeData.decodeRecentErrors(box.get(fieldId), twoWay: true), runtimeData.recentErrors[fieldId]);
      await box.clear();
    });
  });
}
