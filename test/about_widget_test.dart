import 'package:asstra/6.about/text.about.dart';
import 'package:asstra/6.about/view.about.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpAbout(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: AssTraAboutView()));
    await tester.pump();
  }

  Finder faqShown(String title) => find.textContaining(title, findRichText: true);

  testWidgets('a FAQ is opened by its title, next and previous go on with the FAQ, Back returns to the overview', (tester) async {
    await pumpAbout(tester);
    expect(find.text(textAboutFaq1Title), findsOneWidget); // the overview lists the FAQs

    await tester.tap(find.text(textAboutFaq1Title));
    await tester.pump();
    expect(faqShown(textAboutFaq1Title), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, textAboutNextButton));
    await tester.pump();
    expect(faqShown(textAboutFaq2Title), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, textAboutPreviousButton));
    await tester.pump();
    expect(faqShown(textAboutFaq1Title), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, textAboutBackButton));
    await tester.pump();
    expect(find.text(textAboutFaq1Title), findsOneWidget);
  });

  testWidgets('the about page starts with the overview each time it is shown', (tester) async {
    await pumpAbout(tester);
    await tester.tap(find.text(textAboutFaq3Title));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    await pumpAbout(tester);

    expect(find.text(textAboutFaq3Title), findsOneWidget); // the overview is shown
    expect(find.widgetWithText(ElevatedButton, textAboutNextButton), findsNothing); // no FAQ with its buttons
  });
}
