
import 'package:asstra/common/widgets/wait_state_widget.dart';
import 'package:asstra/app.runtime.dart';
import 'package:asstra/text.main.dart';
import 'package:flutter/material.dart';

import '../asstra.constants.dart';
import '../utils/asstra.util.string.dart';
import 'asstra_app_bar.dart';

/// the main page of the running app, set when the app starts; views go back to it with [AppMainPage.goToDefaultPage]
late AppMainPage appMainPage;

class AppMainPage extends StatefulWidget {
  final String title;
  final String mainMenuTitle;
  final Future<List<Widget>> appPagesFuture;
  final List<String> mainMenuNames;
  /// offered if the app cannot start, see [WaitStateWidget.onResetData]
  final Future<void> Function()? onResetData;
  Image? waitStateImage;
  List<Widget> pages = List.empty(growable: true);
  int _selectedIndex = 0;
  /// changes with every return to the default page: the page shown is built anew, not kept with its old state
  int _pageGeneration = 0;
  _AppMainPageState? _state;

  AppMainPage({required this.title, required this.appPagesFuture,
               required this.mainMenuTitle, required this.mainMenuNames,
               this.waitStateImage, this.onResetData, super.key});

  @override State<AppMainPage> createState() => _AppMainPageState();

  /// The context of the main page, which outlives the page shown in it (see [goToDefaultPage]); null if it is not shown.
  BuildContext? get mainContext => _state?.mounted == true ? _state!.context : null;

  /// Closes all pages above the main page, which is the first route, and shows its default page again.
  void goToDefaultPage(BuildContext context) {
    _selectedIndex = 0;
    _pageGeneration++;
    Navigator.popUntil(context, (route) => route.isFirst);
    _state?.refresh();
  }
}


class _AppMainPageState extends State<AppMainPage> {

  @override
  void initState() {
    super.initState();
    widget._state = this;
    // the pages are taken over once, when they are loaded: not while building
    widget.appPagesFuture.then((value) {
      widget.pages..clear()..addAll(value);
      if (appRuntimeData.firstAppStart) {
        widget._selectedIndex = 5; // the first start shows the About page
        appRuntimeData.firstAppStart = false;
      }
      if (mounted) setState(() {});
    }, onError: (_) {}); // shown by the wait state widget
  }

  @override
  void dispose() {
    if (widget._state == this) widget._state = null;
    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override Widget build(BuildContext context) {

    return WaitStateWidget(future: widget.appPagesFuture,
                           targetBuilder: (_) => createContentPage(context, widget.pages),
                           aWaitStateText: appStartWaitStateText,
                           anErrorText: appStartErrorStateText,
                           onResetData: widget.onResetData,
                           aWaitStateImage: widget.waitStateImage);
  }

  Widget createContentPage(BuildContext context, List<Widget> pages) {
    Widget currentTargetWidget;
    if (pages.isNotEmpty) {
      currentTargetWidget = KeyedSubtree(key: ValueKey(widget._pageGeneration), child: pages.elementAt(widget._selectedIndex));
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
      widget._selectedIndex = index;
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
                  selected: widget._selectedIndex == index,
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
