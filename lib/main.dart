import 'package:asstra/6.about/view.about.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.errors.dart';
import 'package:asstra/do.init.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import '1.library.train.and.play/do.train_and_play.dart';
import '1.library.train.and.play/view.1library.dart';
import '2.manage.knowledge.base/view.manage.overview.dart';
import '3.endless.quiz/view.quizExecution.dart';
import '4.view.hall.of.fame/view.halloffame.dart';
import '5.change.configuration/view.configuration.dart';
import '6.about/text.about.dart';
import 'common/widgets/app_main_page.dart';
import 'do.main.dart';

void main() {
  AssTraErrorReporter.install();
  runApp(const AssTraApp());
}

class AssTraApp extends StatefulWidget {
  const AssTraApp({super.key});

  @override State<AssTraApp> createState() => _AssTraAppState();
}

class _AssTraAppState extends State<AssTraApp> {
  late AppMainPage mainPage;

  @override void initState() {
    super.initState();
    mainPage = createMainPage();
  }

  /// a new main page with its own start: it loads everything again
  AppMainPage createMainPage() {
    appMainPage = AppMainPageController();
    return AppMainPage(key: UniqueKey(),
                       controller: appMainPage,
                       title: textMainAppTitle,
                       mainMenuTitle: textMainmenuTitle,
                       appPagesFuture: createAppPages(),
                       mainMenuNames: createPageNames(),
                       waitStateImage: assTraLogo,
                       onResetData: resetData);
  }

  /// the app could not start with the saved data: delete it and start again
  Future<void> resetData() async {
    await AssTraDbInit.deleteAllData();
    if (mounted) setState(() => mainPage = createMainPage());
  }

  @override Widget build(BuildContext context) {
    var asstraColorScheme = ColorScheme.fromSeed(seedColor: Colors.blue.shade800, secondary: Colors.blue.shade300, tertiary: Colors.blue.shade100);

    return MaterialApp(
      navigatorKey: AssTraErrorReporter.navigatorKey,
      title: textMainAppName,
      theme: ThemeData(
        colorScheme: asstraColorScheme,
        useMaterial3: true,
      ),
      home: mainPage
    );
  }

  Future<List<Widget>> createAppPages() async {
    AssTraRuntimeData appData = await AssTraDbInit.load();
    appRuntimeData = appData;
    List<Widget> toReturn = List<Widget>.empty(growable: true);
    toReturn.add(AssTraLibrary(choices: LibraryChoices.fromSettings(appData.lastValueSetting)));
    toReturn.add(AssTraManageKnowledgeView(libraryData: appData.knowledgeFields));
    toReturn.add(const AssTraEndlessQuizView());
    toReturn.add(AssTraHallOfFameView(highScoreListKey: '', newEntryFor: '', execResult: ExecResult.empty()));
    toReturn.add(AssTraConfigView(appData.appConfigData));
    toReturn.add(AssTraAboutView(faqNumber: 0));

    if (toReturn.length != createPageNames().length) {
      throw Exception("Illegal Argument: Lists must not mismatch in length!");
    }
    return toReturn;
  }

  List<String> createPageNames() {
    return [textMainmenuGotoLibrary, textMainmenuGotoImportExport, textMainmenuGotoEndlessQuiz,
            textMainmenuGotoHallOfFame, textMainmenuGotoAppConfig, textMainmenuGotoAbout];
  }

}
