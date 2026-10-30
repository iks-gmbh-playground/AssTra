import 'package:asstra/common/utils/asstra.util.dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// a page with a button which opens the dialog; the answer of the dialog ends up in the returned list
  Future<List<Object?>> pumpDialogOpener(WidgetTester tester, Future<Object?> Function(BuildContext context) openDialog) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var answers = <Object?>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
        TextButton(onPressed: () async => answers.add(await openDialog(context)), child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    return answers;
  }

  Future<Object?> decision(BuildContext context) => AssTraDialogUtil.showDecisionBox(context, 'Title', 'Really?');
  Future<Object?> answerBox(BuildContext context) => AssTraDialogUtil.showAnswerBox(context, 'Answer', 'Hint');

  /// leaves the dialog like a user does without pressing a button of it
  final dismissals = <String, Future<void> Function(WidgetTester tester)>{
    'a tap beside the dialog': (tester) => tester.tapAt(const Offset(5, 5)),
    'the back button': (tester) async => tester.state<NavigatorState>(find.byType(Navigator)).maybePop(),
  };

  group('decision box', () {
    testWidgets('returns true for "Yes, do it!" and false for "No, cancel."', (tester) async {
      var answers = await pumpDialogOpener(tester, decision);
      await tester.tap(find.text('Yes, do it!'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No, cancel.'));
      await tester.pumpAndSettle();

      expect(answers, [true, false]);
    });

    dismissals.forEach((name, dismiss) {
      testWidgets('is answered with false by $name', (tester) async {
        var answers = await pumpDialogOpener(tester, decision);

        await dismiss(tester);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(AlertDialog), findsNothing);
        expect(answers, [false]);
      });
    });
  });

  group('answer box', () {
    testWidgets('returns the button which was pressed', (tester) async {
      var answers = await pumpDialogOpener(tester, answerBox);
      for (var button in ['Select', 'Skip', 'Back']) {
        await tester.tap(find.text(button));
        await tester.pumpAndSettle();
        if (button != 'Back') {
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
        }
      }

      expect(answers, [AnswerChoice.select, AnswerChoice.skip, AnswerChoice.back]);
    });

    dismissals.forEach((name, dismiss) {
      testWidgets('is answered with "back" by $name', (tester) async {
        var answers = await pumpDialogOpener(tester, answerBox);

        await dismiss(tester);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(answers, [AnswerChoice.back]);
      });
    });
  });
}
