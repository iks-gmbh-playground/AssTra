import 'dart:async';

import 'package:asstra/common/utils/asstra.util.errors.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(navigatorKey: AssTraErrorReporter.navigatorKey, home: const Scaffold(body: Text('app'))));
  }

  setUp(AssTraErrorReporter.reset);

  final problemTitle = find.textContaining(textSaveFailedTitle);

  testWidgets('a write in the background which fails is shown, the app goes on', (tester) async {
    await pumpApp(tester);

    AssTraErrorReporter.inBackground(Future<void>.error(StateError('disk full')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(problemTitle, findsOneWidget);
    expect(find.text(textSaveFailedMessage, findRichText: true), findsOneWidget);
  });

  testWidgets('a write which works shows nothing', (tester) async {
    await pumpApp(tester);

    AssTraErrorReporter.inBackground(Future<void>.value());
    await tester.pumpAndSettle();

    expect(problemTitle, findsNothing);
  });

  testWidgets('failures one after the other show one message, the next failure after closing it shows it again', (tester) async {
    await pumpApp(tester);

    for (var i = 0; i < 3; i++) {
      AssTraErrorReporter.inBackground(Future<void>.error(StateError('disk full $i')));
    }
    await tester.pumpAndSettle();
    expect(problemTitle, findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(problemTitle, findsNothing);

    AssTraErrorReporter.inBackground(Future<void>.error(StateError('disk full again')));
    await tester.pumpAndSettle();
    expect(problemTitle, findsOneWidget);
  });

  testWidgets('a failure of a write which is slow is reported when it happens', (tester) async {
    await pumpApp(tester);
    var failing = Completer<void>();

    AssTraErrorReporter.inBackground(failing.future);
    await tester.pump();
    expect(problemTitle, findsNothing);

    failing.completeError(StateError('late'));
    await tester.pumpAndSettle();

    expect(problemTitle, findsOneWidget);
  });

  test('without a page to show it on the failure is only logged', () async {
    AssTraErrorReporter.inBackground(Future<void>.error(StateError('no navigator')));
    await Future<void>.delayed(Duration.zero);
  });
}
