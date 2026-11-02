
import 'package:asstra/common/widgets/wait_state_widget.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import '../asstra.constants.dart';
import '../utils/asstra.util.string.dart';
import 'asstra_app_bar.dart';

/// The way to the main page of the running app: views go back to it with [goToDefaultPage].
/// It is set when the app starts (see [AssTraApp]) and replaced when the app data is deleted.
late AppMainPageController appMainPage;

/// Controls the [AppMainPage] which is shown; the page itself keeps its state. Not a widget: it holds no view state.
class AppMainPageController {
  _AppMainPageState? _state;

  /// Closes all pages above the main page, which is the first route, and shows its default page again.
  void goToDefaultPage(BuildContext context) {
    Navigator.popUntil(context, (route) => route.isFirst);
    _state?.showDefaultPage();
  }

  /// The context of the main page, which outlives the page shown in it; null if it is not shown.
  BuildContext? get mainContext => _state?.mounted == true ? _state!.context : null;
}

class AppMainPage extends StatefulWidget {
  final String title;
  final String mainMenuTitle;
  final Future<List<Widget>> appPagesFuture;
  final List<String> mainMenuNames;
  /// offered if the app cannot start, see [WaitStateWidget.onResetData]
  final Future<void> Function()? onResetData;
  final Image? waitStateImage;
  final AppMainPageController controller;

  const AppMainPage({required this.title, required this.appPagesFuture,
                     required this.mainMenuTitle, required this.mainMenuNames,
                     required this.controller,
                     this.waitStateImage, this.onResetData, super.key});

  @override State<AppMainPage> createState() => _AppMainPageState();
}


class _AppMainPageState extends State<AppMainPage> {
  /// the pages of the main menu, taken over once they are loaded
  List<Widget> pages = List.empty(growable: true);
  int selectedIndex = 0;
  /// changes with every return to the default page: the page shown is built anew, not kept with its old state
  int pageGeneration = 0;

  @override
  void initState() {
    super.initState();
    widget.controller._state = this;
    // the pages are taken over once, when they are loaded: not while building
    widget.appPagesFuture.then((value) {
      pages..clear()..addAll(value);
      if (appRuntimeData.firstAppStart) {
        selectedIndex = 5; // the first start shows the About page
        appRuntimeData.firstAppStart = false;
      }
      if (mounted) setState(() {});
    }, onError: (_) {}); // shown by the wait state widget
  }

  @override
  void dispose() {
    if (widget.controller._state == this) widget.controller._state = null;
    super.dispose();
  }

  /// called by the controller: the default page is built anew
  void showDefaultPage() {
    if (! mounted) return;
    setState(() {
      selectedIndex = 0;
      pageGeneration++;
    });
  }

  @override Widget build(BuildContext context) {

    return WaitStateWidget(future: widget.appPagesFuture,
                           targetBuilder: (_) => createContentPage(context),
                           waitStateText: appStartWaitStateText,
                           errorText: appStartErrorStateText,
                           onResetData: widget.onResetData,
                           waitStateImage: widget.waitStateImage ?? noImage);
  }

  Widget createContentPage(BuildContext context) {
    Widget currentTargetWidget;
    if (pages.isNotEmpty) {
      currentTargetWidget = KeyedSubtree(key: ValueKey(pageGeneration), child: pages.elementAt(selectedIndex));
    } else {
      if (widget.waitStateImage == null) {
        return WaitStateWidget.createWaitStateScaffold(noImage, appStartWaitStateText, Colors.green);
      }
      return WaitStateWidget.createWaitStateScaffold(widget.waitStateImage!, appStartWaitStateText, Colors.green);
    }

    return Scaffold(
        appBar: AssTraAppBar(mainTitle: widget.title, subTitle: '', subTitleSubLine: '', withFlowControlIcon: true),
        body: Center(
          child: currentTargetWidget,
        ),
        drawer: createMainMenu()
    );
  }

  void onTabMenuItem(int index) {
    setState(() {
      selectedIndex = index;
    });
  }

  Drawer createMainMenu() {
      const double margin = 15;
      return Drawer(child: SingleChildScrollView(
        child: ListView(
          shrinkWrap: true,
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.zero, // Important: Remove any padding from the ListView.
          children: [
            SizedBox(
                height: 100,
                child: DrawerHeader(
                  decoration: const BoxDecoration(
                    color: Colors.blue,
                  ),
                  child: Row(children: [AssTraStringUtil.markdownStringToSizedText22(widget.mainMenuTitle),
                                        const Spacer(),
                                        assTraLogo]),
                )
            ),
            ListView.builder(
              physics: const ClampingScrollPhysics(),
              shrinkWrap: true,
              itemCount: widget.mainMenuNames.length,
              itemBuilder: (BuildContext context, int index) {
                return ListTile(
                  title: Container(
                      padding: const EdgeInsets.all(margin),
                      color: Colors.grey.shade300,
                      child: AssTraStringUtil.markdownStringToSizedText22(widget.mainMenuNames.elementAt(index))),
                  selected: selectedIndex == index,
                  onTap: () {
                    onTabMenuItem(index); // Update the state of the app
                    Navigator.pop(context); // close the drawer
                  });
            }),
            const  SizedBox(height: 30),
            const  SizedBox(height: 30, child: iksLogoOhneSchrift),
            const  SizedBox(height: 30)
      ])));
    }
 }
